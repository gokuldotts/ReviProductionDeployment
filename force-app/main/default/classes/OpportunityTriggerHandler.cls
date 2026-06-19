public class OpportunityTriggerHandler implements TriggerInterface{
    public void beforeInsert(List<SObject> newList) {
      OpportunityTriggerHelper.addSalesAgent((List<Opportunity>) newList);
    }
    public void beforeUpdate(List<SObject> newList, Map<Id, SObject> oldMap) {
      OpportunityTriggerHelper.validateOpportunity((List<Opportunity>) newList);
      OpportunityTriggerHelper.updateUnitStatus((List<Opportunity>) newList, (Map<Id, Opportunity>) oldMap);
      OpportunityTriggerHelper.assignCRM((List<Opportunity>) newList,(Map<Id, Opportunity>) oldMap);
      OpportunityTriggerHelper.syncOpportunityStage((List<Opportunity>) newList);
    }
    
    public void afterInsert(List<SObject> newList, Map<Id, SObject> oldMap) {
      OpportunityTriggerHelper.createDocuments((List<Opportunity>) newList);
       OpportunityTriggerHelper.sendEmailandNotification((List<Opportunity>) newList,(Map<Id, Opportunity>) oldMap);

    }
    
    public void afterUpdate(List<SObject> newList, Map<Id, SObject> oldMap) {
       OpportunityTriggerHelper.handleCRMAdminUpdate((List<Opportunity>) newList,(Map<Id, Opportunity>) oldMap);// Added By RR 02-06
       OpportunityTriggerHelper.sendEmailandNotification((List<Opportunity>) newList,(Map<Id, Opportunity>) oldMap);
       OpportunityTriggerHelper.adjustPaymentOfNewOpp((List<Opportunity>) newList,(Map<Id, Opportunity>) oldMap);
       //OpportunityTriggerHelper.handleCommission((List<Opportunity>)newList,(Map<Id, Opportunity>)oldMap); //Added By RR 15-04 comment By RR 15-06
       OpportunityTriggerHelper.trackWonLostOpportunities((List<Opportunity>) newList,(Map<Id, Opportunity>) oldMap);
    }
    
    public void beforeDelete(List<SObject> oldList, Map<Id, SObject> oldMap) {}
    
    public void afterDelete(List<SObject> oldList, Map<Id, SObject> oldMap) {}
    
}