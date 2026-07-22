/**
@author : Ashish Rana
@createdDate : 17/07/2025
@LastModifiedDate: 17/07/2025
@Description : Helper class to Assign leads to the marketing users.
*/
public without sharing class LeadTriggerHelper {
    private static final String META_LEAD_SOURCE = 'Scalehub (Meta ads)';
    private static final String TRASH_STATUS = 'Trash';
    private static final String TRASH_EVENT_NAME = 'LeadMarkedTrash';
    private static final String TRASH_EVENT_DESCRIPTION = 'Lead - Marked as Trash';
    
    public static void leadAssigments(List<Lead> newList){
        Set<Id> leadIds = new Set<Id>();
        for(Lead lead : newList){
            leadIds.add(lead.Id);
        }
        LeadTriggerHelper.assignToAgent(leadIds);
        
    }
    
    /*@future
    public static void assignToAgent(Set<Id> leadIds){
        List<Lead> leadList = [SELECT Id,Email, OwnerId,RecordTypeId,LeadSource FROM Lead WHERE Id IN :leadIds];
        if(leadList!=null){
            RoundRobinAssignmentHelper.assignToAgent('Lead',(List<Lead>) leadList);
        }
    }*/
    @future
    public static void assignToAgent(Set<Id> leadIds){
        
        List<Lead> leadList = [
            SELECT Id, OwnerId, CreatedById
            FROM Lead
            WHERE Id IN :leadIds
        ];
        System.debug('leadIds-->' + leadIds);
        System.debug('leadList-->' + leadList);
        if(leadList.isEmpty()) return;
        
        Set<Id> userIds = new Set<Id>();
        for(Lead l : leadList){
            if(l.CreatedById != null){
                userIds.add(l.CreatedById);
            }
        }
        
        Map<Id, User> userMap = new Map<Id, User>(
            [SELECT Id, Profile.Name FROM User WHERE Id IN :userIds]
        );
        
        List<Lead> leadsForRR = new List<Lead>();
        
        for(Lead l : leadList){
            User creator = userMap.get(l.CreatedById);
            
            if(creator == null || creator.Profile.Name != 'Sales Agent'){
                leadsForRR.add(l);
            }
        }
        
        if(!leadsForRR.isEmpty()){
            RoundRobinAssignmentHelper.assignToAgent('Lead', leadsForRR);
        }
    }

    public static void convertQualifiedLeads(List<Lead> newLeads, Map<Id, Lead> oldMap){
        System.debug('newLeads-->'+newLeads);
        
        List<Database.LeadConvert> leadConvertList = new List<Database.LeadConvert>();
        
        // Round Robin Users
        List<Round_Robin_User__c> rrUsers = [
            SELECT Id, User__c, Total_Assigned_Count__c, Priority__c
            FROM Round_Robin_User__c
            WHERE IsActive__c = TRUE
            AND Object_Name__c = 'Opportunity'
            ORDER BY Total_Assigned_Count__c ASC, Priority__c ASC
        ];
        
        if(rrUsers.isEmpty()) return;
        
        // Get Converted Status
        LeadStatus convertStatus = [
            SELECT MasterLabel FROM LeadStatus WHERE IsConverted = TRUE LIMIT 1
        ];
        
        Integer rrIndex = 0;
        Integer rrSize = rrUsers.size();
        
        Set<Id> ownerIds = new Set<Id>();
        for(Lead ld : newLeads){
            if(ld.OwnerId != null){
                ownerIds.add(ld.OwnerId);
            }
        }
        
        Map<Id, User> userMap = new Map<Id, User>(
            [SELECT Id, Profile.Name FROM User WHERE Id IN :ownerIds]
        );
        
        for(Lead ld : newLeads){
            
            if(ld.Status == 'Qualified' && !ld.IsConverted){
                
                if(oldMap != null && oldMap.containsKey(ld.Id)){
                    if(oldMap.get(ld.Id).Status == 'Qualified'){
                        continue;
                    }
                }
                
                Database.LeadConvert lc = new Database.LeadConvert();
                lc.setLeadId(ld.Id);
                lc.setConvertedStatus(convertStatus.MasterLabel);
                lc.setDoNotCreateOpportunity(false);
                
                User ownerUser = userMap.get(ld.OwnerId);
                
                if(ownerUser != null && ownerUser.Profile.Name == 'TeleSales Agent'){
                    Round_Robin_User__c selectedUser = rrUsers[rrIndex];
                    lc.setOwnerId(selectedUser.User__c);
                    
                    selectedUser.Total_Assigned_Count__c += 1;
                    
                    rrIndex++;
                    if(rrIndex >= rrSize){
                        rrIndex = 0;
                    } 
                }
                else{
                    lc.setOwnerId(ld.OwnerId); // bypass round robin
                }
                
                leadConvertList.add(lc);
            }
        }
        
        if(!leadConvertList.isEmpty()){
            
            for(Database.LeadConvert lc : leadConvertList){
                lc.setBypassAccountDedupeCheck(true);
                lc.setBypassContactDedupeCheck(true);
            }
            
            List<Database.LeadConvertResult> results =
                Database.convertLead(leadConvertList, false);
            
            System.debug('results-->'+results);
            
            for(Database.LeadConvertResult res : results){
                if(!res.isSuccess()){
                    System.debug(res.getErrors());
                }
            }
            
            // Update RR counts
            if(!rrUsers.isEmpty()){
                update rrUsers;
            }
        }
    }

    public static void updateFields(List<Lead> newList, Map<Id, Lead> oldMap) {
        List<Opportunity> oppsToUpdate = new List<Opportunity>();
        
        for (Lead l : newList) {
            Lead oldLead = oldMap.get(l.Id);
            
            if (l.IsConverted && !oldLead.IsConverted) {
                if (l.ConvertedOpportunityId != null) {
                    
                    String firstName = l.FirstName != null ? l.FirstName : '';
                    String lastName  = l.LastName != null ? l.LastName : '';
                    
                    Opportunity opp = new Opportunity(
                        Id = l.ConvertedOpportunityId,
                        Primary_Email__c = l.Email,
                        Lead_Priority__c = l.Rating,
                        LeadSource = l.LeadSource,
                        Lead_Status__c = l.Status,
                        Lead_Agent__c = l.Lead_Agent__c,
                        Lead_Created_Date__c = Date.valueOf(l.CreatedDate),
                        
                        Name = (firstName + ' ' + lastName).trim()
                    );
                    
                    oppsToUpdate.add(opp);
                }
            }
        }
        
        if (!oppsToUpdate.isEmpty()) {
            update oppsToUpdate;
        }
    }
            
    /*public static void updateEmail(List<Lead> newList){
for(Lead lead : newList){
lead.Email = lead.Primary_Email__c;
}

}

public static void assignTOSalesAdmin(List<Lead> newList, Map<Id, Lead> oldMap){
User salesAdmin = [SELECT Id, Name, Email FROM User WHERE Email = 'minel.fific@revirealty.com' LIMIT 1];
for (Lead l : newList) {
Lead oldLead = oldMap.get(l.Id);
if(l.Status == 'Qualified' && l.Status != oldLead.Status){
//l.OwnerId =  salesAdmin.Id;
}
}
}*/
   
    public static void convertedLeadsFromMeta(
    List<Lead> newList,
    Map<Id, Lead> oldMap
    ) {

        Set<Id> qualifiedLeadIds = new Set<Id>();

        for (Lead newLead : newList) {

            Lead oldLead = oldMap.get(newLead.Id);

            // Example condition:
            // Status changed to 'Qualified'
            if (oldLead.Status != 'Converted'
                && newLead.Status == 'Converted' && newLead.LeadSource == META_LEAD_SOURCE) {

                qualifiedLeadIds.add(newLead.Id);
            }
        }

        if (!qualifiedLeadIds.isEmpty()) {
            FacebookConversionTracker.sendQualifiedEvent(qualifiedLeadIds);
        }
    }

    /**
     * Sends a Meta custom event when a Scalehub lead is moved to Trash.
     *
     * @param newList Updated Lead records from the trigger context.
     * @param oldMap Previous Lead values keyed by Id.
     */
    public static void trackMetaLeadsMarkedTrash(
        List<Lead> newList,
        Map<Id, Lead> oldMap
    ) {
        Set<Id> trashLeadIds = new Set<Id>();

        for (Lead newLead : newList) {
            Lead oldLead = oldMap.get(newLead.Id);

            if (oldLead == null) {
                continue;
            }

            if (newLead.LeadSource == META_LEAD_SOURCE
                && oldLead.Status != TRASH_STATUS
                && newLead.Status == TRASH_STATUS) {

                trashLeadIds.add(newLead.Id);
            }
        }

        for (Id leadId : trashLeadIds) {
            FacebookConversionTracker.sendCustomEvent(
                leadId,
                TRASH_EVENT_NAME,
                TRASH_EVENT_DESCRIPTION,
                null
            );
        }
    }
}