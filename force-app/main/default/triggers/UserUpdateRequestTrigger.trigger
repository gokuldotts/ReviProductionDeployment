trigger UserUpdateRequestTrigger on User_Update_Request__c (after update) {
   List<User_Update_Request__c> approvedList = new List<User_Update_Request__c>();

    for (User_Update_Request__c rec : Trigger.new) {
        User_Update_Request__c oldRec = Trigger.oldMap.get(rec.Id);

        if (rec.Approval_Status__c == 'Approved' && oldRec.Approval_Status__c != 'Approved') {
            approvedList.add(rec);
        }
    }

    if (!approvedList.isEmpty()) {
        UserUpdateRequestHandler.updateAccounts(approvedList);
    }
}