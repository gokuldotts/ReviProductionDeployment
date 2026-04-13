/**
@author : Ashish Rana
@createdDate : 17/07/2025
@LastModifiedDate: 17/07/2025
@Description : Trigger on Lead Object
*/
trigger LeadTrigger on Lead (after Insert, after update, after delete, before Insert, before update, before delete){
    system.debug('evi_Utility.ignoreLeadTrigger-->'+Revi_Utility.ignoreLeadTrigger);
    if (Revi_Utility.ignoreLeadTrigger == false) {
        TriggerFactory.createHandler(Lead.sObjectType);
    }
}