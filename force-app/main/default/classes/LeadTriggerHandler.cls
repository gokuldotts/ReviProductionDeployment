public class LeadTriggerHandler implements TriggerInterface{
    public void beforeInsert(List<SObject> newList) {
        //LeadTriggerHelper.updateEmail((List<Lead>) newList);
       // LeadTriggerHelper.brokerError((List<Lead>) newList);
    }
    public void beforeUpdate(List<SObject> newList, Map<Id, SObject> oldMap) {
        //LeadTriggerHelper.updateEmail((List<Lead>) newList);
        //LeadTriggerHelper.assignTOSalesAdmin((List<Lead>) newList, (Map<Id, Lead>) oldMap);
      //  LeadTriggerHelper.brokerError((List<Lead>) newList);
    }
    
    public void afterInsert(List<SObject> newList,Map<Id, SObject> oldMap) {
        LeadTriggerHelper.leadAssigments((List<Lead>) newList);
     LeadReassignmentHandler.startInactivityTimer((List<Lead>) newList);

    }
    
    public void afterUpdate(List<SObject> newList, Map<Id, SObject> oldMap) {
    LeadTriggerHelper.updateFields((List<Lead>) newList, (Map<Id, Lead>) oldMap);
    LeadTriggerHelper.convertQualifiedLeads((List<Lead>) newList, (Map<Id, Lead>) oldMap);
    LeadTriggerHelper.convertedLeadsFromMeta((List<Lead>) newList, (Map<Id, Lead>) oldMap);
    LeadTriggerHelper.trackMetaLeadsMarkedTrash((List<Lead>) newList, (Map<Id, Lead>) oldMap);
    LeadReassignmentHandler.handleLeadUpdate((List<Lead>) newList, (Map<Id, Lead>) oldMap);
    LeadReassignmentHandler.killTimerOnActivity((List<Lead>) newList, (Map<Id, Lead>) oldMap);
    }
    
    public void beforeDelete(List<SObject> oldList, Map<Id, SObject> oldMap) {}
    
    public void afterDelete(List<SObject> oldList, Map<Id, SObject> oldMap) {}
    
}
