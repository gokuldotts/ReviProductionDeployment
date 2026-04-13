public without sharing class CustomDocManageController {
    
    @AuraEnabled(cacheable=false)
    public static List<Document_Set_Up_Config__mdt> getDocMetaDataInfo(Id recordId) {
        String sObjectName = recordId.getSObjectType().getDescribe().getName();
        System.debug('sObjectName: ' + sObjectName);   
        system.debug('result'+[SELECT Id, MasterLabel,Sobject__c,View_Access__c FROM Document_Set_Up_Config__mdt WHERE Sobject__c = :sObjectName]);
        return [SELECT Id, MasterLabel,Sobject__c,View_Access__c FROM Document_Set_Up_Config__mdt WHERE Sobject__c = :sObjectName];
    }
    
    @AuraEnabled(cacheable=false)
    public static List<Document__c> getDocumentList(string recordId, string sObjectLookupApiname) {
        system.debug('recordId '+ recordId);
        system.debug('sObjectLookupApiname' + sObjectLookupApiname);
        string queryVal;
        if(sObjectLookupApiname == 'Account'){
            queryVal = 'Select id,Name,Document_Name__c,Content_Document_Id__c,Opportunity__c From Document__c Where Account__c =:recordId' ;
        }
        if(sObjectLookupApiname == 'Opportunity'){
            queryVal = 'Select id,Name,Document_Name__c,Content_Document_Id__c,Opportunity__c From Document__c Where Opportunity__c =:recordId' ;
        }
        if(sObjectLookupApiname == 'Broker__c'){
            queryVal = 'Select id,Name,Document_Name__c,Content_Document_Id__c,Opportunity__c From Document__c Where Broker_Agency__c =:recordId' ;
        }
        if(sObjectLookupApiname == 'Contract'){
            queryVal = 'Select id,Name,Document_Name__c,Content_Document_Id__c,Opportunity__c From Document__c Where Contract__c =:recordId' ;
        }


        
        system.debug(database.query(queryVal));  
        system.debug(sObjectLookupApiname);  
        return database.query(queryVal);
    } 
    @AuraEnabled
    public static Document__c addFilesonRecord(String base64, String filename,Document__c documentObj){       
        try {           
            ContentVersion cv = createContentVersion(base64, filename);            
            ContentDocumentLink cdl = createContentLink(cv.Id, documentObj.Id);
            documentObj.Content_Version_Id__c= cv.id;
            documentObj.Content_Document_Id__c = cdl.ContentDocumentId;
            update documentObj;
            System.debug('documentObj - ' + documentObj);
            return documentObj;   
        } catch (Exception exp) {
            insert ErrorLogHelper.createLog('CustomDocManageController', 'addFilesonRecord',exp.getMessage(), exp.getTypeName(), 'Exception', exp.getLineNumber());
            throw new AuraHandledException(exp.getMessage());
        }
    }
    
    // Required for file upload
    public static ContentVersion createContentVersion(String base64, String filename) {
        try {
            ContentVersion cv = new ContentVersion();
            cv.VersionData = EncodingUtil.base64Decode(base64);
            cv.Title = filename;
            cv.Origin = 'H';
            cv.PathOnClient = '/' + filename;
            insert cv;
            return cv;
        } catch(DMLException exp) {
            System.debug(exp);
            insert ErrorLogHelper.createLog('CustomDocManageController', 'createContentVersion',exp.getMessage(), exp.getTypeName(), 'Exception', exp.getLineNumber());
            return null;
        }
    }
    
    // used in file upload
    public static ContentDocumentLink createContentLink(String contentVersionId, String recordId) {
        try {
            if (contentVersionId == null || recordId == null) { return null; }
            ContentDocumentLink cdl = new ContentDocumentLink();
            cdl.ContentDocumentId = [SELECT ContentDocumentId FROM ContentVersion WHERE Id =: contentVersionId].ContentDocumentId;
            cdl.LinkedEntityId = recordId;       
            cdl.ShareType = 'V';
            
            insert cdl;
            return cdl;
        } catch(DMLException exp) {
            System.debug(exp);  
            insert ErrorLogHelper.createLog('CustomDocManageController', 'createContentLink',exp.getMessage(), exp.getTypeName(), 'Exception', exp.getLineNumber());
            return null;
        }
    }
    @AuraEnabled
    public static void deleteFile(String documentId) {
        try{
            List<Document__c> docRecords = [SELECT Id, Content_Document_Id__c FROM Document__c WHERE Id = :documentId];
            
            Id contentDocumentId = docRecords[0].Content_Document_Id__c;
            
            delete new ContentDocument(Id = contentDocumentId);
            for(Document__c doc:docRecords){
                doc.Content_Document_Id__c='';
                doc.Content_Version_Id__c='';
                update doc;
            }               
        } catch (Exception exp) {
            insert ErrorLogHelper.createLog('CustomDocManageController', 'deleteFile',exp.getMessage(), exp.getTypeName(), 'Exception', exp.getLineNumber());
            throw new Auraexception(exp.getMessage());
        }
    }   
}