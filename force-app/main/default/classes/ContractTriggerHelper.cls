public class ContractTriggerHelper {
    public static void createDocuments(List<Contract> newContractList){
        List<Document_Set_Up_Config__mdt> documentList = [SELECT Id, MasterLabel FROM Document_Set_Up_Config__mdt WHERE Sobject__c ='Contract'];
        List<Document__c> docListForContract = new List<Document__c>();
        for(Contract con : newContractList){
            for(Document_Set_Up_Config__mdt doc : documentList){
                Document__c conDoc = new Document__c();
                conDoc.Contract__c = con.Id;
                conDoc.Document_Name__c = doc.MasterLabel;
                docListForContract.add(conDoc);
            }
        }
        if(!docListForContract.isEmpty()){
            insert docListForContract;
        }
        
    }
    public static void assignCRM(List<Contract> newContractList) {
        
        Contract_Assignment_Config__mdt cfg = Contract_Assignment_Config__mdt.getInstance('Contract_Assignment');
        
        List<Id> admins = new List<Id>();
        if (cfg.User_1__c != null) admins.add(cfg.User_1__c);
        if (cfg.User_2__c != null) admins.add(cfg.User_2__c);
        if (cfg.User_3__c != null) admins.add(cfg.User_3__c);
        
        if (admins.isEmpty()) return;
        
        // Load last assigned user
        Contract_Assignment__c setting = [SELECT Id, Last_Assigned_User__c FROM Contract_Assignment__c 
                                           WHERE Name = 'Last Assigned UserId' LIMIT 1];
        
        Id lastAssigned = setting.Last_Assigned_User__c;
        
        for (Contract cont : newContractList) {
                Integer nextIndex = 0;
                if (lastAssigned != null && admins.contains(lastAssigned)) {
                    nextIndex = admins.indexOf(lastAssigned) + 1;
                    if (nextIndex >= admins.size()) {
                        nextIndex = 0; // rotate
                    }
                }
                
                Id assignTo = admins[nextIndex];
                cont.OwnerId = assignTo;
                lastAssigned = assignTo;
            }
        
        // Save last assigned user
        setting.Last_Assigned_User__c = lastAssigned;
        upsert setting;
    }
    
}