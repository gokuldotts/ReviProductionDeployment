public without sharing class GetLatestFileRecord {
    @AuraEnabled
    public static ContentVersion getLatestFile(Id recordId, String documentName) {
        System.debug('recordId--.'+recordId);
        String sObjectName;
        List<ContentDocumentLink> links = [SELECT ContentDocumentId FROM ContentDocumentLink WHERE LinkedEntityId = :recordId];
        System.debug('links--.'+links);

        if (links.isEmpty()) return null;
        
        Set<Id> docIds = new Set<Id>();
        for (ContentDocumentLink link : links) {
            docIds.add(link.ContentDocumentId);
        }
        
        List<ContentVersion> files = [SELECT Id, Title, CreatedDate, FileExtension, VersionData, ContentDocumentId
                                      FROM ContentVersion WHERE ContentDocumentId IN :docIds AND IsLatest = true ORDER BY CreatedDate DESC LIMIT 1];
        
        if(recordId != null){
            sObjectName = recordId.getSObjectType().getDescribe().getName();
        }
        
        if (recordId != null && String.isNotBlank(DocumentName) && sObjectName == 'Opportunity'
            && files != null && !files.isEmpty()) {
                
                Document__c getdoc = [SELECT Id, Document_Name__c, Content_Document_Id__c
                                      FROM Document__c WHERE Document_Name__c = :DocumentName AND Opportunity__c = :recordId LIMIT 1];
                
                if (getdoc !=null && files[0].ContentDocumentId != null) {
                    Document__c doc = getdoc;
                    doc.Content_Document_Id__c = files[0].ContentDocumentId;
                    update doc;
                }
                
                List<ContentDocumentLink> existingLinks = [SELECT Id FROM ContentDocumentLink WHERE LinkedEntityId = :getdoc.Id];
                
                if (!existingLinks.isEmpty()) {
                    //delete existingLinks;
                }
                if (files[0].ContentDocumentId != null) {
                    ContentDocumentLink cdl = new ContentDocumentLink();
                    cdl.ContentDocumentId = files[0].ContentDocumentId;
                    cdl.LinkedEntityId = getdoc.Id;
                    cdl.ShareType = 'V';
                    insert cdl;
                }
                GetLatestFileRecord.sendDocForApproval(getdoc,DocumentName);
            }
        
        if (recordId != null && String.isNotBlank(DocumentName) && sObjectName == 'Contract'
            && files != null && !files.isEmpty()) {
                
                Document__c getdoc = [SELECT Id, Document_Name__c, Content_Document_Id__c
                                      FROM Document__c WHERE Document_Name__c = :DocumentName AND Contract__c = :recordId LIMIT 1];
                
                if (getdoc !=null && files[0].ContentDocumentId != null) {
                    Document__c doc = getdoc;
                    doc.Content_Document_Id__c = files[0].ContentDocumentId;
                    update doc;
                }
                
                List<ContentDocumentLink> existingLinks = [SELECT Id FROM ContentDocumentLink WHERE LinkedEntityId = :getdoc.Id];
                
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
        
        
        return files.isEmpty() ? null : files[0];
    }
    public static void sendDocForApproval(Document__c doc, String documentName){
        if(doc.Content_Document_Id__c!=null && documentName == 'Reservation Form'){
            Approval.ProcessSubmitRequest req = new Approval.ProcessSubmitRequest();
            req.setObjectId(doc.Id);
            req.setProcessDefinitionNameOrId('Reservation_Document_Approval');
            Approval.ProcessResult result = Approval.process(req);
        }
    }
}