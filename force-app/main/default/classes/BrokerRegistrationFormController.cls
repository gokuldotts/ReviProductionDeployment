public without sharing class BrokerRegistrationFormController {
	
    @AuraEnabled
    public static Id getContentDocId(String contVersionId){
        ContentVersion cv = [Select Id, ContentDocumentId from ContentVersion where id=:contVersionId];
        return cv.ContentDocumentId;
    }
    
    @AuraEnabled(cacheable=true)
    public static List<Project__c> getProjects(){
        List<Project__c> projectsList = new List<Project__c>();
        projectsList = [SELECT ID,NAME FROM Project__c];
        return projectsList;
    }
    
    @AuraEnabled
    public static void createContentLink(List<Id> contentDocList, String linkEntityId){
        List<ContentDocumentLink> cdlInsertList = new List<ContentDocumentLink>();
        for(Id cdl: contentDocList){
            ContentDocumentLink cd = new ContentDocumentLink();
            cd.ContentDocumentId = cdl;
            cd.LinkedEntityId = linkEntityId;
            cdlInsertList.add(cd);
        }
        if(cdlInsertList.size()>0){
            try{
            	insert cdlInsertList;
            } catch (Exception e) {
            	system.debug('~~Exception: '+e);
            	throw new AuraHandledException(e.getMessage());    
            }
        }
    }
    
    @AuraEnabled
    public static String commitBrokerData(Broker__c brokerData){
        if(brokerData!=null){
             try{
                brokerData.Is_created_through_site__c = true;
            	insert brokerData;
                return brokerData.Id;
             } catch (Exception e) {
            	system.debug('~~Exception: '+e);
            	throw new AuraHandledException(e.getMessage());    
            }
        } else {
            return null;
        }
    }
    
    @AuraEnabled
    public static String commitProjectData(List<Tower__c> projectData){
        if(projectData.size()>0){
            try{
            	insert projectData;
                return JSON.serialize(projectData);
             } catch (Exception e) {
            	system.debug('~~Exception: '+e);
            	throw new AuraHandledException(e.getMessage());    
            }
        } else {
            return null;
        }
    }
    
    //check owner duplicates based on email id
    @AuraEnabled
    public static List<Broker_Owner__c> checkDuplicateOwner(String email) {
        return [SELECT Id FROM Broker_Owner__c WHERE Email__c = :email Limit 1];
    }

    @AuraEnabled
             public static String commitOwnerData(List<Broker_Owner__c> ownerData){
               if(ownerData.size()>0){
                   try{
                    insert ownerData;
                     return JSON.serialize(ownerData);
                  } catch (Exception e) {
                system.debug('~~Exception: '+e);
                    throw new AuraHandledException(e.getMessage());    
                }
               } else {
                   return null;
            }
        }

    @AuraEnabled
    public static String commitAgentData(List<Broker_Agent__c> agentData){
        if(agentData.size()>0){
            try{
            	insert agentData;
                return JSON.serialize(agentData);
             } catch (Exception e) {
            	system.debug('~~Exception: '+e);
            	throw new AuraHandledException(e.getMessage());    
            }
        } else {
            return null;
        }
    }
    
    /*@AuraEnabled
    public static String commitAttachmentData(List<ContentDocumentLink> attachmentData){
        if(attachmentData.size()>0){
            try{
            	insert attachmentData;
                return JSON.serialize(attachmentData);
             } catch (Exception e) {
            	system.debug('~~Exception: '+e);
            	throw new AuraHandledException(e.getMessage());    
            }
        } else {
            return null;
        }
    }*/

    // Wrapper to match JS data
    public class AttachmentWrapper {
    @AuraEnabled public Id brokerId { get; set; }
    @AuraEnabled public String label { get; set; }
    @AuraEnabled public String fileName { get; set; }
    @AuraEnabled public Id contentDocId { get; set; }
    @AuraEnabled public Boolean isFileUploaded { get; set; }
        public AttachmentWrapper() {}

    }

    @AuraEnabled
    public static String commitAttachmentData(List<AttachmentWrapper> attachmentData) {
    System.debug('~~~AttachmentData Apex: ' + attachmentData);

        if (attachmentData == null || attachmentData.isEmpty()) {
            return null;
        }

        Id brokerId = attachmentData[0].brokerId;

        // 1️⃣ Fetch Document__c records created for this Broker
        Map<String, Document__c> docByLabel = new Map<String, Document__c>();
        for (Document__c doc : [
            SELECT Id, Document_Name__c
            FROM Document__c
            WHERE Broker_Agency__c = :brokerId
        ]) {
            docByLabel.put(doc.Document_Name__c, doc);
        }

        List<ContentDocumentLink> linksToInsert = new List<ContentDocumentLink>();
        List<Document__c> docsToUpdate = new List<Document__c>();
        System.debug(attachmentData);
        // 2️⃣ Match label → Document__c and link file
        for (AttachmentWrapper att : attachmentData) {

            if (!att.isFileUploaded || att.contentDocId == null) {
                continue;
            }

            if (!docByLabel.containsKey(att.label)) {
                continue;
            }

            Document__c docRec = docByLabel.get(att.label);

            linksToInsert.add(new ContentDocumentLink(
                ContentDocumentId = att.contentDocId,
                LinkedEntityId   = docRec.Id,
                ShareType        = 'V',
                Visibility       = 'AllUsers'
            ));

            docRec.Content_Document_Id__c = att.contentDocId;
            docsToUpdate.add(docRec);
        }

        // 3️⃣ DML
        if (!linksToInsert.isEmpty()) {
            insert linksToInsert;
        }

        if (!docsToUpdate.isEmpty()) {
            update docsToUpdate;
        }

        return 'SUCCESS';
    }

    
    @AuraEnabled(cacheable=true)
    public static List<String> getLocationPicklistValues() {
       
        List<String> values = new List<String>();
        Schema.DescribeFieldResult fieldResult = Schema.Broker__c.Location__c.getDescribe();
        for (Schema.PicklistEntry entry : fieldResult.getPicklistValues()) {
            values.add(entry.getValue());
        }
        return values;
    }
    
}