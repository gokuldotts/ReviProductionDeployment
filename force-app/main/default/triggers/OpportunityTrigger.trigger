trigger OpportunityTrigger on Opportunity (after Insert, after update, after delete, before Insert, before update, before delete){
    if (Revi_Utility.ignoreOpportunityTrigger == false) {
        TriggerFactory.createHandler(Opportunity.sObjectType);
    }
}