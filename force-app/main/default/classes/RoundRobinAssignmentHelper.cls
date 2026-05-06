public class RoundRobinAssignmentHelper {
    private static final String ALIYA_USER_NAME = 'Aliya Bethurkar';
    private static final Set<String> ALIYA_ONLY_LEAD_SOURCES = new Set<String>{
        'Alcaz Media (Google Ads)',
        'Property Finder - Listings',
        'Bayut - Listings',
        'Other Sources',
        'Others'
    };

    public static void assignToAgent(String objectName, List<SObject> records) {
        if (records == null || records.isEmpty()) return;
        System.debug('RoundRobinAssignmentHelper.assignToAgent called for object: ' + objectName + ' with records: ' + records);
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
            // ── Re-query to get RecordTypeId safely ──
            Set<Id> leadIds = new Map<Id, Lead>(newLeads).keySet();
            if (leadIds.isEmpty()) return;

            Map<Id, Id> leadToRecordTypeId = new Map<Id, Id>();
            Map<Id, String> leadToLeadSource = new Map<Id, String>();
            for (Lead l : [
                SELECT Id, RecordTypeId, LeadSource
                FROM   Lead
                WHERE  Id IN :leadIds
            ]) {
                leadToRecordTypeId.put(l.Id, l.RecordTypeId);
                leadToLeadSource.put(l.Id, l.LeadSource);
            }

            List<Lead> aliyaOnlyLeads = new List<Lead>();
            List<Lead> roundRobinLeads = new List<Lead>();
            for (Lead lead : newLeads) {
                if (ALIYA_ONLY_LEAD_SOURCES.contains(leadToLeadSource.get(lead.Id))) {
                    aliyaOnlyLeads.add(lead);
                } else {
                    roundRobinLeads.add(lead);
                }
            }

            // Step 1: Build Record Type → List<Profile> (fixes overwrite bug)
            List<Round_Robin_Assignment_Rule__mdt> leadRules = [
                SELECT Object_Type__c, Profile__c, Record_Type__c 
                FROM   Round_Robin_Assignment_Rule__mdt 
                WHERE  Object_Type__c = :objectName
            ];
            Map<String, List<String>> leadTypeToProfilesMap = new Map<String, List<String>>();
            for (Round_Robin_Assignment_Rule__mdt rule : leadRules) {
                if (!String.isBlank(rule.Record_Type__c) && !String.isBlank(rule.Profile__c)) {
                    if (!leadTypeToProfilesMap.containsKey(rule.Record_Type__c)) {
                        leadTypeToProfilesMap.put(rule.Record_Type__c, new List<String>());
                    }
                    leadTypeToProfilesMap.get(rule.Record_Type__c).add(rule.Profile__c);
                }
            }
            System.debug('leadTypeToProfilesMap --> ' + leadTypeToProfilesMap);

            // Step 2: Determine all eligible profiles across all leads
            Map<Id, Schema.RecordTypeInfo> recordTypeInfoMap = Schema.SObjectType.Lead.getRecordTypeInfosById();
            Set<String> profilesNeeded = new Set<String>();
            Map<Id, List<String>> leadToProfiles = new Map<Id, List<String>>();

            for (Lead l : roundRobinLeads) {
                Id rtId = leadToRecordTypeId.get(l.Id);
                Schema.RecordTypeInfo rtInfo = rtId != null ? recordTypeInfoMap.get(rtId) : null;
                String leadType = rtInfo != null ? rtInfo.getName() : '';
                System.debug('leadType --> ' + leadType);

                List<String> profiles = leadTypeToProfilesMap.get(leadType);
                System.debug('profiles --> ' + profiles);

                if (profiles != null && !profiles.isEmpty()) {
                    leadToProfiles.put(l.Id, profiles);
                    profilesNeeded.addAll(profiles);
                }
            }
            System.debug('profilesNeeded --> ' + profilesNeeded);

            // Step 3: Query Round Robin users for all eligible profiles
            Map<String, List<Round_Robin_User__c>> profileToUsersMap = new Map<String, List<Round_Robin_User__c>>();
            // Master map — single source of truth, reflects in-memory count updates
            Map<Id, Round_Robin_User__c> masterUserMap = new Map<Id, Round_Robin_User__c>();

            if (!profilesNeeded.isEmpty()) {
                List<Round_Robin_User__c> allUsers = [
                    SELECT Id, User__c, Total_Assigned_Count__c, Priority__c, Profile__c
                    FROM   Round_Robin_User__c
                    WHERE  IsActive__c    = true
                    AND    Object_Name__c = :objectName
                    AND    Profile__c    IN :profilesNeeded
                    ORDER BY Total_Assigned_Count__c ASC, CreatedDate ASC
                ];
                for (Round_Robin_User__c u : allUsers) {
                    System.debug('user --> ' + u);
                    if (!profileToUsersMap.containsKey(u.Profile__c)) {
                        profileToUsersMap.put(u.Profile__c, new List<Round_Robin_User__c>());
                    }
                    profileToUsersMap.get(u.Profile__c).add(u);
                    masterUserMap.put(u.Id, u); // register in master map
                }
                System.debug('profileToUsersMap --> ' + profileToUsersMap);
            }

            // Step 4: Assign leads — merge users across profiles, re-sort per lead by live count
            List<Lead>       leadToUpdate      = new List<Lead>();
            Map<Id, Integer> userAssignmentMap = new Map<Id, Integer>();
            Set<Id>          assignedLeadIds   = new Set<Id>();

            if (!aliyaOnlyLeads.isEmpty()) {
                List<User> aliyaUsers = [
                    SELECT Id
                    FROM User
                    WHERE Name = :ALIYA_USER_NAME
                    AND IsActive = true
                    LIMIT 1
                ];

                if (!aliyaUsers.isEmpty()) {
                    Id aliyaUserId = aliyaUsers[0].Id;
                    for (Lead lead : aliyaOnlyLeads) {
                        leadToUpdate.add(new Lead(
                            Id = lead.Id,
                            OwnerId = aliyaUserId,
                            Lead_Agent__c = aliyaUserId,
                            Inactivity_Timer_Active__c = false
                        ));
                        assignedLeadIds.add(lead.Id);
                    }
                }
            }

            for (Lead lead : roundRobinLeads) {
                if (assignedLeadIds.contains(lead.Id)) continue;

                List<String> profiles = leadToProfiles.get(lead.Id);
                if (profiles == null || profiles.isEmpty()) continue;

                // Collect eligible RR User Ids across all profiles for this lead
                Set<Id> eligibleRRIds = new Set<Id>();
                for (String profile : profiles) {
                    if (profileToUsersMap.containsKey(profile)) {
                        for (Round_Robin_User__c u : profileToUsersMap.get(profile)) {
                            eligibleRRIds.add(u.Id);
                        }
                    }
                }
                if (eligibleRRIds.isEmpty()) continue;

                // Build eligible list from masterUserMap so counts are always current
                List<Round_Robin_User__c> eligibleUsers = new List<Round_Robin_User__c>();
                for (Id rrId : eligibleRRIds) {
                    eligibleUsers.add(masterUserMap.get(rrId));
                }

                // ── Re-sort by current in-memory Total_Assigned_Count__c ASC ──
                eligibleUsers.sort(new RRUserComparator());

                // Pick user with lowest current count
                Round_Robin_User__c assignedUser = eligibleUsers[0];

                leadToUpdate.add(new Lead(
                    Id            = lead.Id,
                    OwnerId       = assignedUser.User__c,
                    Lead_Agent__c = assignedUser.User__c
                ));
                assignedLeadIds.add(lead.Id);

                // ── Increment in-memory count immediately so next lead picks correctly ──
                assignedUser.Total_Assigned_Count__c =
                    (assignedUser.Total_Assigned_Count__c != null
                        ? assignedUser.Total_Assigned_Count__c
                        : 0) + 1;

                userAssignmentMap.put(
                    assignedUser.Id,
                    userAssignmentMap.containsKey(assignedUser.Id)
                        ? userAssignmentMap.get(assignedUser.Id) + 1
                        : 1
                );

                System.debug('Lead ' + lead.Id 
                    + ' → User: ' + assignedUser.User__c 
                    + ' | Profile: ' + assignedUser.Profile__c 
                    + ' | New Count: ' + assignedUser.Total_Assigned_Count__c);
            }

            // Step 5: Update leads
            if (!leadToUpdate.isEmpty()) {
                Revi_Utility.ignoreLeadTrigger = true;
                update leadToUpdate;
                Set<Id> updatedLeadIds = new Set<Id>();
                for (Lead l : leadToUpdate) {                    
                    if (!ALIYA_ONLY_LEAD_SOURCES.contains(leadToLeadSource.get(l.Id))) {
                        updatedLeadIds.add(l.Id);
                    }
                }
                LeadReassignmentHandler.resetTimerFuture(updatedLeadIds);
                Revi_Utility.ignoreLeadTrigger = false;
            }

            System.debug('leadToUpdate ---> ' + leadToUpdate);
            System.debug('userAssignmentMap ---> ' + userAssignmentMap);

            // Step 6: Update user assignment counts in DB
            List<Round_Robin_User__c> rrUsersListToUpdate = new List<Round_Robin_User__c>();
            for (Id rrId : userAssignmentMap.keySet()) {
                Round_Robin_User__c u = masterUserMap.get(rrId);
                if (u != null) {
                    rrUsersListToUpdate.add(u); // already has updated count from Step 4
                }
            }
            if (!rrUsersListToUpdate.isEmpty()) {
                update rrUsersListToUpdate;
            }

        } catch (Exception ex) {
            insert ErrorLogHelper.createLog(
                'RoundRobinAssignmentHelper', 'assignToAgent',
                ex.getMessage(), ex.getTypeName(), 'Exception', ex.getLineNumber()
            );
        }
    }

    // ── Comparator: sort by Total_Assigned_Count__c ASC ──
    public class RRUserComparator implements Comparator<Round_Robin_User__c> {
        public Integer compare(Round_Robin_User__c a, Round_Robin_User__c b) {
            Decimal countA = a.Total_Assigned_Count__c != null ? a.Total_Assigned_Count__c : 0;
            Decimal countB = b.Total_Assigned_Count__c != null ? b.Total_Assigned_Count__c : 0;

            if (countA < countB) return -1;
            if (countA > countB) return 1;

            // ── Tiebreaker: use Id (stable, always unique) ──
            return a.Id < b.Id ? -1 : (a.Id > b.Id ? 1 : 0);
        }
    }
}