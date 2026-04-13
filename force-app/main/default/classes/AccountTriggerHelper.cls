public class AccountTriggerHelper {
        public static void createDocuments(List<Account> newAccList){
        List<Document_Set_Up_Config__mdt> documentList = [SELECT Id, MasterLabel FROM Document_Set_Up_Config__mdt WHERE Sobject__c ='Account'];
        List<Document__c> docListForAccount = new List<Document__c>();
        for(Account acc : newAccList){
            for(Document_Set_Up_Config__mdt doc : documentList){
                Document__c accDoc = new Document__c();
                accDoc.Account__c = acc.Id;
                accDoc.Document_Name__c = doc.MasterLabel;
                docListForAccount.add(accDoc);
            }
        }
        if(!docListForAccount.isEmpty()){
            insert docListForAccount;
        }
        
    }
}