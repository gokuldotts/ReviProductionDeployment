public class BrokerTriggerHandler implements TriggerInterface{
    public void beforeInsert(List<SObject> newList){}
    
    public void beforeUpdate(List<SObject> newList, Map<Id, SObject> oldMap) {}
    
    public void afterInsert(List<SObject> newList,Map<Id, SObject> oldMap) {
      BrokerTriggerHelper.createDocuments((List<Broker__c>) newList);
    }
    
    public void afterUpdate(List<SObject> newList, Map<Id, SObject> oldMap) {}
    
    public void beforeDelete(List<SObject> oldList, Map<Id, SObject> oldMap) {}
    
    public void afterDelete(List<SObject> oldList, Map<Id, SObject> oldMap) {}
}