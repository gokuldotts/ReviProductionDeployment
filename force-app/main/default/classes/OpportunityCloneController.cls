public with sharing class OpportunityCloneController {
    
    @AuraEnabled
    public static Id cloneOpportunityAndCloseOld(Id opportunityId) {
        // 1. Query the Opportunity with fields you need
        Opportunity oldOpp = [SELECT Id,AccountId,Name,StageName,CloseDate,Unit__c,Primary_Email__c,Alternate_Email__c,
                              OwnerId,Lead_Agent__c,Lead_Priority__c,LeadSource,Lead_Status__c,Project_of_Interest__c,
                              View_Prefrence__c,Unit_Type__c,Floor_Preference__c,No_of_Bedroom__c,Direction__c,Description,
                              Mortgage_Amount__c,Mortgage_Bank_Name__c,Mortgage_Loan_Number__c FROM Opportunity WHERE Id = :opportunityId];
        
        // 2. Clone logic
        Opportunity newOpp = oldOpp.clone(false, true, true, true);
        newOpp.Name = oldOpp.Name ;
        newOpp.Old_Opportunity__c = oldOpp.Id;
        newOpp.Unit__c = null; 
        newOpp.StageName = 'Qualification';
        newOpp.CloseDate = oldOpp.CloseDate;
        
        insert newOpp;
        
        Opportunity oldOppUpdate = new Opportunity();
        oldOppUpdate.Id = oldOpp.Id;
        oldOppUpdate.New_Opportunity__c = newOpp.Id;
        oldOppUpdate.Is_Unit_Changed__c = true;
        oldOppUpdate.StageName = 'Closed Lost';
        oldOppUpdate.CloseDate = Date.today();
        oldOppUpdate.Loss_Reason__c = 'Interesting in another Unit';
        update oldOppUpdate;
        
        List<Receipt__c> receipts = [SELECT Id,Amount__c,Payment_Type__c,Payment_Date__c,Receipt_Type__c,
                                     Type__c FROM Receipt__c WHERE Opportunity__c = :opportunityId];
        
        List<Receipt__c> newReceipts = new List<Receipt__c>();
        List<Receipt__c> oldReceipts = new List<Receipt__c>();
        
        for (Receipt__c oldRec : receipts) {
            Receipt__c newRec = oldRec.clone(false, true, false, false);
            newRec.Opportunity__c = newOpp.Id;
            newRec.Is_Carry_Forward__c = true;
            newRec.Old_Receipt__c = oldRec.Id;
            newReceipts.add(newRec);
            
            oldRec.Transferred_To__c = newOpp.Id;
            oldRec.Transfer_Status__c = 'Transferred';
            oldReceipts.add(oldRec);            
        }
        
        if (!newReceipts.isEmpty()) {
            insert newReceipts;
        }
        
        if (!oldReceipts.isEmpty()) {
            Update oldReceipts;
        }
        
        CustomNotificationType notificationType = [SELECT Id, DeveloperName FROM CustomNotificationType WHERE DeveloperName='BellNotification'];
        Set<String> addressee = new Set<String>();
        List<User> userList = [SELECT Id FROM User WHERE Enable_Change_Release_Unit_Notification__c = true AND
                               IsActive = true];
        for(User user :userList){
            addressee.add(user.Id);
        }
        if(oldOpp.Unit__c !=null){
            Product2 unit = [SELECT ID,Name,Unit_Status__c FROM Product2 WHERE Id =:oldOpp.Unit__c];
            unit.Unit_Status__c = 'Available';
            update unit;
            
            Messaging.CustomNotification notification = new Messaging.CustomNotification();
            notification.setTitle('Unit Release Notification – Unit Change Initiated');
            notification.setBody('As part of the process, the previously reserved unit- '+unit.Name+' has been released and is now available.');
            notification.setNotificationTypeId(notificationType.Id);
            notification.setTargetId(oldOpp.Id);
            notification.send(addressee);
        }
        
        return newOpp.Id;
    }
}