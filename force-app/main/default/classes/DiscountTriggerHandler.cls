public class DiscountTriggerHandler implements TriggerInterface {
    public void beforeInsert(List<SObject> newList) {}
    public void beforeUpdate(List<SObject> newList, Map<Id, SObject> oldMap) {
      DiscountTriggerHelper.createChargesOnOpp((List<Discount__c>) newList, (Map<Id, Discount__c>) oldMap);
    }
    
    public void afterInsert(List<SObject> newList,Map<Id, SObject> oldMap) {
      DiscountTriggerHelper.sendDiscountforApproval((List<Discount__c>) newList);
    }
    
    public void afterUpdate(List<SObject> newList, Map<Id, SObject> oldMap) {
        DiscountTriggerHelper.processApprovedDiscounts((List<Discount__c>) newList, (Map<Id, Discount__c>) oldMap);
    }
    
    public void beforeDelete(List<SObject> oldList, Map<Id, SObject> oldMap) {}
    
    public void afterDelete(List<SObject> oldList, Map<Id, SObject> oldMap) {}
    
}