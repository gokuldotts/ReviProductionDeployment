public class RoundRobinAssignmentHelper {
    public static void assignToAgent(String objectName, List<SObject> records) {
        if (records.isEmpty()) return;

        // Check if Round Robin is enabled for this object
        List<Round_Robin_Config__mdt> configs = [
            SELECT Object_Name__c, Is_Enabled__c 
            FROM Round_Robin_Config__mdt 
            WHERE Object_Name__c = :objectName
        ];

        if (configs.isEmpty() || !configs[0].Is_Enabled__c) return;

        assign((List<Lead>)records, objectName);
    }

    private static void assign(List<Lead> newLeads, String objectName) {
        System.debug('newLeads --> ' + newLeads);

        try {
            // Step 1: Fetch Custom Metadata Rules - mapping source to profile
            List<Round_Robin_Assignment_Rule__mdt> leadRules = [SELECT Object_Type__c, Profile__c, Record_Type__c 
                FROM Round_Robin_Assignment_Rule__mdt WHERE Object_Type__c = :objectName ];
                 system.debug('leadRules-->'+leadRules);
            //Map<String, String> sourceToProfileMap = new Map<String, String>();
            Map<String, String> leadTypeToProfileMap = new Map<String, String>();
            for (Round_Robin_Assignment_Rule__mdt rule : leadRules) {
                if (!String.isBlank(rule.Record_Type__c)) {
                    //sourceToProfileMap.put(rule.Record_Type__c.toLowerCase(), rule.Profile__c);
                    leadTypeToProfileMap.put(rule.Record_Type__c, rule.Profile__c);
                }
            }

            // Step 2: Group leads by profile
            Map<String, List<Lead>> profileToLeadsMap = new Map<String, List<Lead>>();
            Map<Id, Schema.RecordTypeInfo> recordTypeInfoMap = Schema.SObjectType.Lead.getRecordTypeInfosById();
            for (Lead l : newLeads) {
               // String source = l.LeadSource != null ? l.LeadSource.toLowerCase() : '';
                Schema.RecordTypeInfo rtInfo = recordTypeInfoMap.get(l.RecordTypeId);
                String leadType = rtInfo.getName();
                system.debug('leadType-->'+leadType);
                String profile = leadTypeToProfileMap.get(leadType);
                system.debug('profile-->'+profile);

                if (profile != null) {
                    if (!profileToLeadsMap.containsKey(profile)) {
                        profileToLeadsMap.put(profile, new List<Lead>());
                    }
                    profileToLeadsMap.get(profile).add(l);
                }
            }

            // Step 3: Query Round Robin Users for all profiles
            Set<String> profileNames = profileToLeadsMap.keySet();
            Map<String, List<Round_Robin_User__c>> profileToUsersMap = new Map<String, List<Round_Robin_User__c>>();

            if (!profileNames.isEmpty()) {
                List<Round_Robin_User__c> allUsers = [SELECT Id, User__c, Total_Assigned_Count__c, Priority__c, Profile__c
                    FROM Round_Robin_User__c WHERE IsActive__c = true AND Object_Name__c = :objectName
                    AND Profile__c IN :profileNames ORDER BY Total_Assigned_Count__c ASC, CreatedDate ASC];

                for (Round_Robin_User__c user : allUsers) {
                system.debug('user-->'+user);
                system.debug('user.Profile__c-->'+user.Profile__c);
                    if (!profileToUsersMap.containsKey(user.Profile__c)) {
                        profileToUsersMap.put(user.Profile__c, new List<Round_Robin_User__c>());
                    }
                    profileToUsersMap.get(user.Profile__c).add(user);
                }
                system.debug('profileToUsersMap-->'+profileToUsersMap);
            }

            // Step 4: Assign leads to users round-robin style
            List<Lead> leadToUpdate = new List<Lead>();
            Map<Id, Integer> userAssignmentMap = new Map<Id, Integer>();

            for (String profile : profileToLeadsMap.keySet()) {
                List<Lead> leads = profileToLeadsMap.get(profile);
                List<Round_Robin_User__c> users = profileToUsersMap.get(profile);

                if (users == null || users.isEmpty()) continue;

                Integer userIndex = 0;
                for (Lead lead : leads) {
                    Round_Robin_User__c assignedUser = users[userIndex];
                    leadToUpdate.add(new Lead(
                        Id = lead.Id,
                        OwnerId = assignedUser.User__c,
                        Lead_Agent__c = assignedUser.User__c
                    ));

                    userAssignmentMap.put(assignedUser.Id,userAssignmentMap.containsKey(assignedUser.Id) ? userAssignmentMap.get(assignedUser.Id) + 1: 1
                    );

                    userIndex = (userIndex + 1);
                    if (userIndex >= users.size()) {
                        userIndex = 0; 
                    }
                }
            }

            // Step 5: Update leads
            if (!leadToUpdate.isEmpty()) {
                Revi_Utility.ignoreLeadTrigger = true;
                update leadToUpdate;
                Set<Id> updatedLeadIds = new Set<Id>();
                for (Lead l : leadToUpdate) {
                    updatedLeadIds.add(l.Id);
                }
                LeadReassignmentHandler.resetTimerFuture(updatedLeadIds);
                Revi_Utility.ignoreLeadTrigger = false;
            }

            System.debug('leadToUpdate ---> ' + leadToUpdate);
            System.debug('userAssignmentMap ---> ' + userAssignmentMap);

            // Step 6: Update user assignment counts
            List<Round_Robin_User__c> rrUsersListToUpdate = new List<Round_Robin_User__c>();
            for (String profile : profileToUsersMap.keySet()) {
                for (Round_Robin_User__c user : profileToUsersMap.get(profile)) {
                    if (userAssignmentMap.containsKey(user.Id)) {
                        user.Total_Assigned_Count__c += userAssignmentMap.get(user.Id);
                        rrUsersListToUpdate.add(user);
                    }
                }
            }

            if (!rrUsersListToUpdate.isEmpty()) {
                update rrUsersListToUpdate;
            }

        } catch (Exception ex) {
            insert ErrorLogHelper.createLog('RoundRobinAssignmentHelper', 'assignToAgent',ex.getMessage(), ex.getTypeName(), 'Exception', ex.getLineNumber()
            );
        }
    }
}