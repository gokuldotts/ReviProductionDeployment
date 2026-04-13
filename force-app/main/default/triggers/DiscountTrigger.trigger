trigger DiscountTrigger on Discount__c (after Insert, after update, after delete, before Insert, before update, before delete){
    if (Revi_Utility.ignoreDiscountTrigger == false) {
        TriggerFactory.createHandler(Discount__c.sObjectType);
    }
}