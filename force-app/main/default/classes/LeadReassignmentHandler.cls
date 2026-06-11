/* 
    Description: Helper class to assign records to agents in a round-robin manner based on custom metadata configurations via scheduled batch
*/

public without sharing class LeadReassignmentHandler {

    // ─────────────────────────────────────────────────────────────
    // Called from afterInsert — starts timer AFTER round robin assigns
    // Uses @future because leadAssigments() is also @future
    // ─────────────────────────────────────────────────────────────
    public static void startInactivityTimer(List<Lead> newLeads) {
        Set<Id> leadIds = new Set<Id>();
        for (Lead l : newLeads) {
            if (!l.IsConverted) leadIds.add(l.Id);
        }
        if (!leadIds.isEmpty()) startTimerFuture(leadIds);
    }

    @future
    private static void startTimerFuture(Set<Id> leadIds) {
        List<Lead> leads = [
            SELECT Id, Lead_Assignment_Time__c,
                Inactivity_Timer_Active__c,
                Missed_By_Agent__c,
                Reminder_15_Sent__c,
                Warning_30_Sent__c
            FROM   Lead
            WHERE  Id IN :leadIds
            AND    IsConverted = false
        ];

        DateTime now = DateTime.now();

        for (Lead l : leads) {
            l.Lead_Assignment_Time__c    = now;
            l.Inactivity_Timer_Active__c = true;
            l.Missed_By_Agent__c         = null;
            l.Reminder_15_Sent__c        = false;
            l.Warning_30_Sent__c         = false;
        }
        Revi_Utility.ignoreLeadTrigger = true;
        update leads;
        Revi_Utility.ignoreLeadTrigger = false;

        // No scheduling needed — permanent per-minute job handles it
    }

    // ─────────────────────────────────────────────────────────────
    // Called from afterUpdate
    // Resets timer on owner change or status flipped back to New
    // ─────────────────────────────────────────────────────────────
    public static void handleLeadUpdate(List<Lead> newList, Map<Id, Lead> oldMap) {
        Set<Id> leadIds = new Set<Id>();
        for (Lead l : newList) {
            Lead old = oldMap.get(l.Id);
            Boolean ownerChanged = l.OwnerId != old.OwnerId;
            Boolean statusReset  = l.Status == 'New'
                                   && old.Status != 'New'
                                   && l.Follow_up_Status__c == 'Not contacted to the customer';
            if ((ownerChanged || statusReset) && !l.IsConverted) {
                leadIds.add(l.Id);
            }
        }
        if (!leadIds.isEmpty()) resetTimerFuture(leadIds);
    }

    
    public static void resetTimerFuture(Set<Id> leadIds) {
        List<Lead> leads = [
            SELECT Id, Name, OwnerId,
                Lead_Assignment_Time__c,
                Inactivity_Timer_Active__c,
                Missed_By_Agent__c,
                Reminder_15_Sent__c,
                Warning_30_Sent__c,
                Primary_Mobile__c,
                Alternate_Mobile__c,
                Lead_Number__c,
                LeadSource,
                Other_Lead_Source__c,
                Project_of_Interest__c,
                Broker__c,
                Status,
                Follow_up_Status__c,
                Original_Lead_Received_Date__c,
                Owner.Email,
                Owner.Name
            FROM   Lead
            WHERE  Id IN :leadIds
            AND    IsConverted = false
        ];

        DateTime now = DateTime.now();

        for (Lead l : leads) {
            l.Lead_Assignment_Time__c    = now;
            l.Inactivity_Timer_Active__c = true;
            l.Missed_By_Agent__c         = null;
            l.Reminder_15_Sent__c        = false;
            l.Warning_30_Sent__c         = false;
        }

        Revi_Utility.ignoreLeadTrigger = true;
        update leads;
        Revi_Utility.ignoreLeadTrigger = false;

        sendInitialAlertEmails(leads);

        // No scheduling needed — permanent per-minute job handles it
    }

    // ─────────────────────────────────────────────────────────────
    // Kills timer when agent updates Status or Follow_up_Status__c
    // ─────────────────────────────────────────────────────────────
    public static void killTimerOnActivity(List<Lead> newList, Map<Id, Lead> oldMap) {
        // Build a Set of Ids to avoid DML on Trigger.new records (read-only in after context)
        Set<Id> idsToKill = new Set<Id>();
        for (Lead l : newList) {
            Lead old = oldMap.get(l.Id);
            if (old == null) continue;

            // Skip converted leads or conversions in this transaction
            if (l.IsConverted || (!old.IsConverted && l.IsConverted)) continue;

            if (!l.Inactivity_Timer_Active__c) continue;

            Boolean statusActioned   = l.Status != 'New' && old.Status == 'New';
            Boolean followUpActioned = l.Follow_up_Status__c != 'Not contacted to the customer'
                                       && old.Follow_up_Status__c == 'Not contacted to the customer';

            if (statusActioned || followUpActioned) {
                idsToKill.add(l.Id);
            }
        }
        if (!idsToKill.isEmpty()) {
            deactivateTimerByIds(idsToKill);
        }
    }

    // ─────────────────────────────────────────────────────────────
    // Called by TaskActivityTrigger
    // ─────────────────────────────────────────────────────────────
    public static void deactivateTimer(List<Lead> leads) {
        // Keep existing signature for callers that pass populated Lead sObjects
        List<Lead> toUpdate = new List<Lead>();
        for (Lead l : leads) {
            if (l.Inactivity_Timer_Active__c) {
                toUpdate.add(new Lead(Id = l.Id, Inactivity_Timer_Active__c = false));
            }
        }
        if (!toUpdate.isEmpty()) {
            Revi_Utility.ignoreLeadTrigger = true;
            update toUpdate;
            Revi_Utility.ignoreLeadTrigger = false;
        }
    }

    // ─────────────────────────────────────────────────────────────
    // MAIN METHOD — called by batch every 15 mins
    // Decides: send T+15 reminder, T+30 warning, or T+45 reassign
    // ─────────────────────────────────────────────────────────────
    public static void processInactiveLeads() {

        // Business hours: pause 22:00 – 08:00
        Integer hour = DateTime.now().hour();
        if (hour >= 22 || hour < 8) return;

        DateTime now         = DateTime.now();
        DateTime cutoff15    = now.addMinutes(-15);
        DateTime cutoff30    = now.addMinutes(-30);
        DateTime cutoff45    = now.addMinutes(-45);
        List<Lead> allActiveLeads = [
            SELECT Id, Name, OwnerId, Owner.Name, Owner.Email,
                RecordTypeId,
                Lead_Assignment_Time__c,
                Reminder_15_Sent__c,
                Warning_30_Sent__c,
                Primary_Mobile__c,
                Alternate_Mobile__c,
                Broker__c,
                Follow_up_Status__c,
                Lead_Agent__c,
                Project_of_Interest__c,
                Other_Lead_Source__c,
                Original_Lead_Received_Date__c,
                Last_Contact_Date__c,
                Lead_Number__c,
                Facebook_Leadgen_ID__c,
                LeadSource,
                Status,
                Missed_By_Agent__c
            FROM Lead
            WHERE Inactivity_Timer_Active__c = true
            AND Lead_Assignment_Time__c <= :cutoff15
            AND IsConverted = false
            AND Status = 'New'
            AND Follow_up_Status__c = 'Not contacted to the customer'
            AND LeadSource NOT IN (
                'Alcaz Media (Google Ads)',
                'Property Finder - Listings',
                'Bayut - Listings',
                'Other Sources',
                'Others'
            )
        ];
        

        if (allActiveLeads.isEmpty()) return;

        // Bucket leads by what action is needed
        List<Lead> toReassign      = new List<Lead>(); // T+45 — reassign now
        List<Lead> toWarn          = new List<Lead>(); // T+30 — final warning email
        List<Lead> toRemind        = new List<Lead>(); // T+15 — soft reminder email

        for (Lead l : allActiveLeads) {
            DateTime assigned = l.Lead_Assignment_Time__c;

            if (assigned <= cutoff45) {
                // T+45 reached — reassign
                toReassign.add(l);

            } else if (assigned <= cutoff30 && l.Warning_30_Sent__c == false) {
                // T+30 reached and warning not yet sent
                toWarn.add(l);

            } else if (assigned <= cutoff15 && l.Reminder_15_Sent__c == false) {
                // T+15 reached and reminder not yet sent
                toRemind.add(l);
            }
        }

        // ── Send T+15 Reminders ──
        if (!toRemind.isEmpty()) {
            sendReminderEmails(toRemind, 15);
            List<Lead> flagUpdate = new List<Lead>();
            for (Lead l : toRemind) {
                flagUpdate.add(new Lead(Id = l.Id, Reminder_15_Sent__c = true));
            }
            Revi_Utility.ignoreLeadTrigger = true;
            update flagUpdate;
            Revi_Utility.ignoreLeadTrigger = false;
        }

        // ── Send T+30 Final Warnings ──
        if (!toWarn.isEmpty()) {
            sendReminderEmails(toWarn, 30);
            List<Lead> flagUpdate = new List<Lead>();
            for (Lead l : toWarn) {
                flagUpdate.add(new Lead(Id = l.Id, Warning_30_Sent__c = true));
            }
            Revi_Utility.ignoreLeadTrigger = true;
            update flagUpdate;
            Revi_Utility.ignoreLeadTrigger = false;
        }

        // ── Reassign T+45 ──
        if (!toReassign.isEmpty()) {
            reassignLeads(toReassign);
        }
    }

    // ─────────────────────────────────────────────────────────────
    // Sends T+15 or T+30 email TO THE AGENT (not manager)
    // ─────────────────────────────────────────────────────────────
    private static void sendReminderEmails(List<Lead> leads, Integer minutesMark) {
        List<Messaging.SingleEmailMessage> emails = new List<Messaging.SingleEmailMessage>();

        for (Lead l : leads) {
            String subject;
            String bodyHeading;
            String bodyColor;

            if (minutesMark == 15) {
                subject     = 'Reminder: New Lead ' + l.Name + ' requires your attention';
                bodyHeading = '15-Minute Reminder — Please contact this lead now';
                bodyColor   = '#F59B00'; // amber
            } else {
                subject     = 'URGENT: Lead ' + l.Name + ' will be reassigned in 15 minutes';
                bodyHeading = 'Final Warning — Lead will be reassigned at 45 minutes';
                bodyColor   = '#C00000'; // red
            }

            Messaging.SingleEmailMessage mail = new Messaging.SingleEmailMessage();
            mail.setTargetObjectId(l.OwnerId); // email goes to the assigned agent
            mail.setSaveAsActivity(false);
            mail.setSubject(subject);
            mail.setHtmlBody(
                '<div style="font-family:Arial;font-size:13px;">' +
                '<p>Hi ' + escNull(l.Owner.Name) + ',</p>' + 
                '<div style="background:' + bodyColor + ';color:#fff;padding:12px 16px;border-radius:4px 4px 0 0;">' +
                '<strong>' + bodyHeading + '</strong></div>' +
                '<table border="1" cellpadding="8" cellspacing="0" style="border-collapse:collapse;width:100%;">' +
                '<tr><td width="40%"><b>Lead Name</b></td><td>'           + escNull(l.Name)                           + '</td></tr>' +
                '<tr><td><b>Lead Number</b></td><td>'                     + escNull(l.Lead_Number__c)                 + '</td></tr>' +
                '<tr><td><b>Lead Source</b></td><td>'                     + escNull(l.LeadSource)                     + '</td></tr>' +
                '<tr><td><b>Project of Interest</b></td><td>'             + escNull(l.Project_of_Interest__c)         + '</td></tr>' +
                '<tr><td><b>Primary Mobile</b></td><td>'                  + escNull(l.Primary_Mobile__c)              + '</td></tr>' +
                '<tr><td><b>Follow Up Status</b></td><td>'                + escNull(l.Follow_up_Status__c)            + '</td></tr>' +
                '<tr><td><b>Assigned At</b></td><td>'                     + String.valueOf(l.Lead_Assignment_Time__c) + '</td></tr>' +
                '</table>' +
                '<p style="margin-top:12px;">Please log a call or update the Follow Up Status immediately to retain this lead.</p>' +
                '</div>'
            );
            mail.setToAddresses(new String[] { l.Owner.Email }); // send to agent's email
            mail.setWhatId(l.Id); // links email to the lead record
            emails.add(mail);
        }

        if (!emails.isEmpty()) Messaging.sendEmail(emails, false);
    }

    // ─────────────────────────────────────────────────────────────
    // Reassigns leads — uses same Round_Robin_User__c logic
    // Skips previous owner
    // ─────────────────────────────────────────────────────────────
    private static void reassignLeads(List<Lead> overdueLeads) {

        // ── Step 1: Build Record Type → List<Profile> map ──
        List<Round_Robin_Assignment_Rule__mdt> leadRules = [
            SELECT Record_Type__c, Profile__c
            FROM   Round_Robin_Assignment_Rule__mdt
            WHERE  Object_Type__c = 'Lead'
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

        // ── Step 2: Query RecordTypeId per lead ──
        Map<Id, Id> leadToRecordTypeId = new Map<Id, Id>();
        for (Lead l : [
            SELECT Id, RecordTypeId
            FROM   Lead
            WHERE  Id IN :overdueLeads
        ]) {
            leadToRecordTypeId.put(l.Id, l.RecordTypeId);
        }

        // ── Step 3: Determine all eligible profiles per lead ──
        Map<Id, Schema.RecordTypeInfo> rtInfoMap      = Schema.SObjectType.Lead.getRecordTypeInfosById();
        Set<String>                    profilesNeeded = new Set<String>();
        Map<Id, List<String>>          leadToProfiles = new Map<Id, List<String>>();

        for (Lead l : overdueLeads) {
            Id rtId = leadToRecordTypeId.get(l.Id);
            Schema.RecordTypeInfo rtInfo = rtId != null ? rtInfoMap.get(rtId) : null;
            String leadType = rtInfo != null ? rtInfo.getName() : '';
            List<String> profiles = leadTypeToProfilesMap.get(leadType);
            if (profiles != null && !profiles.isEmpty()) {
                leadToProfiles.put(l.Id, profiles);
                profilesNeeded.addAll(profiles);
            }
        }

        // ── Step 4: Fetch previously assigned user IDs per lead from history ──
        Set<Id> leadIds = new Map<Id, Lead>(overdueLeads).keySet();
        Map<Id, Set<Id>> leadToPreviouslyAssignedUsers = new Map<Id, Set<Id>>();
        for (Lead_Reassignment_History__c hist : [
            SELECT Lead__c, New_Owner__c
            FROM   Lead_Reassignment_History__c
            WHERE  Lead__c IN :leadIds
        ]) {
            if (!leadToPreviouslyAssignedUsers.containsKey(hist.Lead__c)) {
                leadToPreviouslyAssignedUsers.put(hist.Lead__c, new Set<Id>());
            }
            leadToPreviouslyAssignedUsers.get(hist.Lead__c).add(hist.New_Owner__c);
        }

        // ── Step 5: Fetch Round Robin users + build masterUserMap ──
        Map<String, List<Round_Robin_User__c>> profileToUsersMap = new Map<String, List<Round_Robin_User__c>>();
        Map<Id, Round_Robin_User__c>           masterUserMap     = new Map<Id, Round_Robin_User__c>();

        if (!profilesNeeded.isEmpty()) {
            List<Round_Robin_User__c> allUsers = [
                SELECT Id, User__c, Total_Assigned_Count__c, Priority__c, Profile__c,Is_Allowed_Facebook_Leads__c,IsActive__c
                FROM   Round_Robin_User__c
                WHERE  IsActive__c    = true
                AND    Object_Name__c = 'Lead'
                AND    Profile__c    IN :profilesNeeded
                AND    Is_Allowed_Facebook_Leads__c = true
                ORDER BY Total_Assigned_Count__c ASC, CreatedDate ASC
            ];
            for (Round_Robin_User__c u : allUsers) {
                if (!profileToUsersMap.containsKey(u.Profile__c)) {
                    profileToUsersMap.put(u.Profile__c, new List<Round_Robin_User__c>());
                }
                profileToUsersMap.get(u.Profile__c).add(u);
                masterUserMap.put(u.Id, u); // single source of truth
            }
        }

        String defaultOwnerId = Label.Default_Lead_Owner_Id;

        List<Lead_Reassignment_History__c> historyList  = new List<Lead_Reassignment_History__c>();
        List<Lead>                         leadsToUpdate = new List<Lead>();
        Map<Id, Integer>                   userCountMap  = new Map<Id, Integer>();

        for (Lead l : overdueLeads) {
            String       previousOwnerId = l.OwnerId;
            String       nextOwnerId     = defaultOwnerId;
            List<String> profiles        = leadToProfiles.get(l.Id);

            if (profiles != null && !profiles.isEmpty()) {

                // ── Collect eligible RR User Ids across all profiles ──
                Set<Id> eligibleRRIds = new Set<Id>();
                for (String profile : profiles) {
                    if (profileToUsersMap.containsKey(profile)) {
                        for (Round_Robin_User__c u : profileToUsersMap.get(profile)) {
                            eligibleRRIds.add(u.Id);
                        }
                    }
                }

                // ── Build eligible list from masterUserMap (live counts) ──
                List<Round_Robin_User__c> eligibleUsers = new List<Round_Robin_User__c>();
                for (Id rrId : eligibleRRIds) {
                    eligibleUsers.add(masterUserMap.get(rrId));
                }

                // ── Re-sort by live count ASC, Id as tiebreaker ──
                eligibleUsers.sort(new RRUserComparator());

                // ── Build already-assigned set for this lead ──
                Set<Id> alreadyAssigned = leadToPreviouslyAssignedUsers.containsKey(l.Id)
                    ? leadToPreviouslyAssignedUsers.get(l.Id)
                    : new Set<Id>();
                alreadyAssigned.add((Id) previousOwnerId);

                // Pass 1 — pick first user NOT previously assigned to this lead
                Round_Robin_User__c picked = null;
                for (Round_Robin_User__c u : eligibleUsers) {
                    if (!alreadyAssigned.contains(u.User__c)) {
                        picked = u;
                        break;
                    }
                }

                // Pass 2 — all previously assigned; pick lowest count, skip current owner only
                if (picked == null) {
                    for (Round_Robin_User__c u : eligibleUsers) {
                        if (u.User__c != (Id) previousOwnerId) {
                            picked = u;
                            break;
                        }
                    }
                }

                // Pass 3 — edge case: only one user and they are the current owner
                if (picked == null && !eligibleUsers.isEmpty()) {
                    picked = eligibleUsers[0];
                }

                if (picked != null) {
                    nextOwnerId = picked.User__c;

                    // ── Increment in-memory count immediately so next lead sorts correctly ──
                    picked.Total_Assigned_Count__c =
                        (picked.Total_Assigned_Count__c != null
                            ? picked.Total_Assigned_Count__c
                            : 0) + 1;

                    userCountMap.put(
                        picked.Id,
                        userCountMap.containsKey(picked.Id)
                            ? userCountMap.get(picked.Id) + 1
                            : 1
                    );
                }
            }

            historyList.add(new Lead_Reassignment_History__c(
                Lead__c              = l.Id,
                Previous_Owner__c    = previousOwnerId,
                New_Owner__c         = nextOwnerId,
                Reassignment_Time__c = DateTime.now(),
                Reason__c            = 'Inactivity SLA Breach — 45 mins, Status: New, Follow Up: Not contacted to the customer'
            ));

            l.OwnerId                    = nextOwnerId;
            l.Lead_Agent__c              = nextOwnerId;
            l.Lead_Assignment_Time__c    = DateTime.now(); // ← THIS IS THE CRITICAL FIX
            l.Missed_By_Agent__c         = l.Owner.Name;
            l.Inactivity_Timer_Active__c = true;
            l.Reminder_15_Sent__c        = false;
            l.Warning_30_Sent__c         = false;
            
            leadsToUpdate.add(l);
        }

        if (!historyList.isEmpty()) insert historyList;

        if (!leadsToUpdate.isEmpty()) {
            Revi_Utility.ignoreLeadTrigger = true;
            update leadsToUpdate;
            Revi_Utility.ignoreLeadTrigger = false;
        }

        // ── Update Round Robin counts in DB via masterUserMap (already incremented) ──
        List<Round_Robin_User__c> rrToUpdate = new List<Round_Robin_User__c>();
        for (Id rrId : userCountMap.keySet()) {
            Round_Robin_User__c u = masterUserMap.get(rrId);
            if (u != null) rrToUpdate.add(u);
        }
        if (!rrToUpdate.isEmpty()) update rrToUpdate;

        sendEscalationEmails(overdueLeads);
    }

    // ── Comparator: sort by count ASC, Id as tiebreaker for even distribution ──
    public class RRUserComparator implements Comparator<Round_Robin_User__c> {
        public Integer compare(Round_Robin_User__c a, Round_Robin_User__c b) {
            Decimal countA = a.Total_Assigned_Count__c != null ? a.Total_Assigned_Count__c : 0;
            Decimal countB = b.Total_Assigned_Count__c != null ? b.Total_Assigned_Count__c : 0;

            if (countA < countB) return -1;
            if (countA > countB) return  1;

            // Tiebreaker — stable, always unique
            return a.Id < b.Id ? -1 : (a.Id > b.Id ? 1 : 0);
        }
    }
    // ─────────────────────────────────────────────────────────────
    // Escalation email to Head of Sales after reassignment
    // ─────────────────────────────────────────────────────────────
    public static void sendEscalationEmails(List<Lead> missedLeads) {
        //String headOfSalesId = Label.Head_Of_Sales_User_Id;
        String managerEmails = Label.Sales_Manager_Emails; // comma-separated list of additional manager emails
        List<String> managerEmailList = new List<String>();
        if (!String.isBlank(managerEmails)) {
            managerEmailList = managerEmails.split(',');
        }
        List<Messaging.SingleEmailMessage> emails = new List<Messaging.SingleEmailMessage>();

        for (Lead l : missedLeads) {
            Messaging.SingleEmailMessage mail = new Messaging.SingleEmailMessage();
            //mail.setTargetObjectId(headOfSalesId);
            mail.setSaveAsActivity(false);
            mail.setSubject('Lead SLA Breach — Reassigned: ' + l.Name + ' [' + escNull(l.Lead_Number__c) + ']');
            mail.setHtmlBody(
                '<div style="font-family:Arial;font-size:13px;">' +
                '<div style="background:#1F4E79;color:#fff;padding:12px 16px;border-radius:4px 4px 0 0;">' +
                '<strong>Lead Automatically Reassigned — SLA Breach</strong></div>' +
                '<table border="1" cellpadding="8" cellspacing="0" style="border-collapse:collapse;width:100%;">' +
                '<tr><td width="40%"><b>Lead Name</b></td><td>'           + escNull(l.Name)                           + '</td></tr>' +
                '<tr><td><b>Lead Number</b></td><td>'                     + escNull(l.Lead_Number__c)                 + '</td></tr>' +
                '<tr><td><b>Missed By Agent</b></td><td>'                 + escNull(l.Missed_By_Agent__c)             + '</td></tr>' +
                '<tr><td><b>Lead Source</b></td><td>'                     + escNull(l.LeadSource)                     + '</td></tr>' +
                '<tr><td><b>Project of Interest</b></td><td>'             + escNull(l.Project_of_Interest__c)         + '</td></tr>' +
                '<tr><td><b>Primary Mobile</b></td><td>'                  + escNull(l.Primary_Mobile__c)              + '</td></tr>' +
                '<tr><td><b>Status</b></td><td>'                          + escNull(l.Status)                         + '</td></tr>' +
                '<tr><td><b>Follow Up Status</b></td><td>'                + escNull(l.Follow_up_Status__c)            + '</td></tr>' +
                '<tr><td><b>Originally Assigned At</b></td><td>'          + String.valueOf(l.Lead_Assignment_Time__c) + '</td></tr>' +
                '</table>' +
                '<p style="margin-top:12px;color:#C00000;"><strong>Action Required:</strong> Please review and follow up.</p>' +
                '</div>'
            );
            List<String> toAddresses = new List<String>();
            if (l.Owner.Email != null) {
                toAddresses.add(l.Owner.Email);
            }
            toAddresses.addAll(managerEmailList);

            mail.setToAddresses(toAddresses);
            mail.setWhatId(l.Id); // links email to the lead record
            emails.add(mail);
        }

        if (!emails.isEmpty()) Messaging.sendEmail(emails, false);
    }

    private static String escNull(String val) {
        return val == null ? '—' : val;
    }

    // ─────────────────────────────────────────────────────────────
    // T+0 Initial Alert — sends full lead details to assigned agent
    // Called from startTimerFuture after timer fields are set
    // ─────────────────────────────────────────────────────────────
    // Deactivate timer using fresh queried records by Id to avoid updating Trigger.new in after context
    private static void deactivateTimerByIds(Set<Id> leadIds) {
        if (leadIds == null || leadIds.isEmpty()) return;

        List<Lead> toUpdate = new List<Lead>();
        for (Lead l : [
            SELECT Id, Inactivity_Timer_Active__c
            FROM Lead
            WHERE Id IN :leadIds
            AND IsConverted = false
            AND Inactivity_Timer_Active__c = true
        ]) {
            toUpdate.add(new Lead(Id = l.Id, Inactivity_Timer_Active__c = false));
        }

        if (!toUpdate.isEmpty()) {
            Revi_Utility.ignoreLeadTrigger = true;
            update toUpdate;
            Revi_Utility.ignoreLeadTrigger = false;
        }
    }

    private static void sendInitialAlertEmails(List<Lead> leads) {
        List<Messaging.SingleEmailMessage> emails = new List<Messaging.SingleEmailMessage>();

        for (Lead l : leads) {
            Messaging.SingleEmailMessage mail = new Messaging.SingleEmailMessage();
            mail.setTargetObjectId(l.OwnerId); // to the assigned agent
            mail.setSaveAsActivity(false);
            mail.setWhatId(l.Id); // links email to the lead record
            mail.setSubject('New Lead Assigned: ' + l.Name + ' [' + escNull(l.Lead_Number__c) + ']');
            mail.setToAddresses(new String[] { l.Owner.Email }); // send to agent's email
            mail.setHtmlBody(
                '<div style="font-family:Arial;font-size:13px;">' +
                '<p>Hi ' + escNull(l.Owner.Name) + ',</p>' +
                '<div style="background:#1F4E79;color:#fff;padding:12px 16px;border-radius:4px 4px 0 0;">' +
                '<strong>New Lead Assigned to You — Please action within 45 minutes</strong></div>' +
                '<table border="1" cellpadding="8" cellspacing="0" style="border-collapse:collapse;width:100%;">' +
                '<tr style="background:#f2f2f2;"><td width="40%"><b>Field</b></td><td><b>Details</b></td></tr>' +
                '<tr><td><b>Lead Name</b></td><td>'            + escNull(l.Name)                           + '</td></tr>' +
                '<tr><td><b>Lead Number</b></td><td>'          + escNull(l.Lead_Number__c)                 + '</td></tr>' +
                '<tr><td><b>Primary Mobile</b></td><td>'       + escNull(l.Primary_Mobile__c)              + '</td></tr>' +
                '<tr><td><b>Alternate Mobile</b></td><td>'     + escNull(l.Alternate_Mobile__c)            + '</td></tr>' +
                '<tr><td><b>Lead Source</b></td><td>'          + escNull(l.LeadSource)                     + '</td></tr>' +
                '<tr><td><b>Other Lead Source</b></td><td>'    + escNull(l.Other_Lead_Source__c)           + '</td></tr>' +
                '<tr><td><b>Project of Interest</b></td><td>'  + escNull(l.Project_of_Interest__c)         + '</td></tr>' +
                '<tr><td><b>Broker</b></td><td>'               + escNull(l.Broker__c)                      + '</td></tr>' +
                '<tr><td><b>Status</b></td><td>'               + escNull(l.Status)                         + '</td></tr>' +
                '<tr><td><b>Follow Up Status</b></td><td>'     + escNull(l.Follow_up_Status__c)            + '</td></tr>' +
                '<tr><td><b>Original Lead Date</b></td><td>'   + String.valueOf(l.Original_Lead_Received_Date__c) + '</td></tr>' +
                '<tr><td><b>Assigned At</b></td><td>'          + String.valueOf(l.Lead_Assignment_Time__c) + '</td></tr>' +
                '</table>' +
                '<p style="margin-top:12px;color:#C00000;"><strong>SLA: You have 45 minutes to contact this lead.</strong><br/>' +
                'Log a call or update Follow Up Status to retain ownership.</p>' +
                '</div>'
            );
            emails.add(mail);
        }
        System.debug('Initial Alert Emails to send: ' + emails.size());
        if (!emails.isEmpty()) Messaging.sendEmail(emails, false);
    }
}