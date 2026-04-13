trigger BrokerTrigger on Broker__c (after Insert, after update, after delete, before Insert, before update, before delete){
    if (Revi_Utility.ignoreBrokerTrigger == false) {
        TriggerFactory.createHandler(Broker__c.sObjectType);
    }
}