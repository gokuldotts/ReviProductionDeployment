trigger ContractTrigger on Contract (after Insert, after update, after delete, before Insert, before update, before delete){
        TriggerFactory.createHandler(Contract.sObjectType);
}