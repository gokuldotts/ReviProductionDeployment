public without sharing class BrokerTriggerHelper {
    public static void createDocuments(List<Broker__c> brokerList){
        List<Document_Set_Up_Config__mdt> documentList = [SELECT Id, MasterLabel FROM Document_Set_Up_Config__mdt WHERE Sobject__c ='Broker__c'];
        List<Document__c> docListForBrokerDoc = new List<Document__c>();
        for(Broker__c broker : brokerList){
            for(Document_Set_Up_Config__mdt doc : documentList){
                Document__c brokerDoc = new Document__c();
                brokerDoc.Broker_Agency__c = broker.Id;
                brokerDoc.Document_Name__c = doc.MasterLabel;
                docListForBrokerDoc.add(brokerDoc);
            }
        }
        if(!docListForBrokerDoc.isEmpty()){
            insert docListForBrokerDoc;
        }
        
    }
    
    
}