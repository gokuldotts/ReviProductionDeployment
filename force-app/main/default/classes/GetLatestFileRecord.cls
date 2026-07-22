public without sharing class GetLatestFileRecord {

    public class FileResponseWrapper {
        @AuraEnabled public ContentVersion file;
        @AuraEnabled public Boolean isReservationInApproval;

        public FileResponseWrapper(ContentVersion file, Boolean isReservationInApproval) {
            this.file = file;
            this.isReservationInApproval = isReservationInApproval;
        }
    }

    @AuraEnabled
    public static FileResponseWrapper getLatestFile(Id recordId, String documentName) {

        System.debug('recordId--.'+recordId);
        System.debug('documentName'+documentName);

        String sObjectName;
        Boolean isApproval = false;

        if(recordId != null){
            sObjectName = recordId.getSObjectType().getDescribe().getName();
        }

        if(sObjectName == 'Opportunity'){
            Opportunity opp = [
                SELECT Is_Reservation_In_Approval__c 
                FROM Opportunity 
                WHERE Id = :recordId 
                LIMIT 1
            ];
            isApproval = opp.Is_Reservation_In_Approval__c;
        }

        List<ContentDocumentLink> links = [
            SELECT ContentDocumentId 
            FROM ContentDocumentLink 
            WHERE LinkedEntityId = :recordId 
        ];

        if (links.isEmpty()) {
            return new FileResponseWrapper(null, isApproval);
        }

        Set<Id> docIds = new Set<Id>();
        for (ContentDocumentLink link : links) {
            docIds.add(link.ContentDocumentId);
        }
       system.debug('docIds'+docIds);
        List<ContentVersion> files = [
            SELECT Id, Title, CreatedDate, FileExtension, VersionData, ContentDocumentId
            FROM ContentVersion 
            WHERE ContentDocumentId IN :docIds 
            AND IsLatest = true 
            ORDER BY CreatedDate DESC 
            LIMIT 1
        ];

        if (recordId != null && String.isNotBlank(documentName) && sObjectName == 'Opportunity'
            && files != null && !files.isEmpty()) {

            Document__c getdoc = [
                SELECT Id, Document_Name__c, Content_Document_Id__c
                FROM Document__c 
                WHERE Document_Name__c = :documentName 
                AND Opportunity__c = :recordId 
                LIMIT 1
            ];

            if (getdoc != null && files[0].ContentDocumentId != null) {
                getdoc.Content_Document_Id__c = files[0].ContentDocumentId;
                update getdoc;
            }

            List<ContentDocumentLink> existingLinks = [
                SELECT Id 
                FROM ContentDocumentLink 
                WHERE LinkedEntityId = :getdoc.Id
            ];

            if (files[0].ContentDocumentId != null) {
                ContentDocumentLink cdl = new ContentDocumentLink();
                cdl.ContentDocumentId = files[0].ContentDocumentId;
                cdl.LinkedEntityId = getdoc.Id;
                cdl.ShareType = 'V';
                insert cdl;
            }

            sendDocForApproval(getdoc, documentName);
        }

        if (recordId != null && String.isNotBlank(documentName) && sObjectName == 'Contract'
            && files != null && !files.isEmpty()) {

            Document__c getdoc = [
                SELECT Id, Document_Name__c, Content_Document_Id__c
                FROM Document__c 
                WHERE Document_Name__c = :documentName 
                AND Contract__c = :recordId 
                LIMIT 1
            ];

            if (getdoc != null && files[0].ContentDocumentId != null) {
                getdoc.Content_Document_Id__c = files[0].ContentDocumentId;
                update getdoc;
            }

            List<ContentDocumentLink> existingLinks = [
                SELECT Id 
                FROM ContentDocumentLink 
                WHERE LinkedEntityId = :getdoc.Id
            ];

            if (!existingLinks.isEmpty()) {
                delete existingLinks;
            }

            if (files[0].ContentDocumentId != null) {
                ContentDocumentLink cdl = new ContentDocumentLink();
                cdl.ContentDocumentId = files[0].ContentDocumentId;
                cdl.LinkedEntityId = getdoc.Id;
                cdl.ShareType = 'V';
                insert cdl;
            }
        }

        ContentVersion latestFile = files.isEmpty() ? null : files[0];
         system.debug('latestFile'+latestFile);
        return new FileResponseWrapper(latestFile, isApproval);
    }


    public static void sendDocForApproval(Document__c doc, String documentName){
        if(doc.Content_Document_Id__c != null && documentName == 'Reservation Form'){
            Approval.ProcessSubmitRequest req = new Approval.ProcessSubmitRequest();
            req.setObjectId(doc.Id);
            req.setProcessDefinitionNameOrId('Reservation_Document_Approval');
            Approval.ProcessResult result = Approval.process(req);
        }
    }
}