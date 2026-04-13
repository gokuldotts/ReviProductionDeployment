trigger AccountTrigger on Account(after Insert, after update, after delete, before Insert, before update, before delete){
    system.debug('evi_Utility.ignoreAccountTrigger-->'+Revi_Utility.ignoreAccountTrigger);
    if (Revi_Utility.ignoreAccountTrigger == false) {
        TriggerFactory.createHandler(Account.sObjectType);
    }
}