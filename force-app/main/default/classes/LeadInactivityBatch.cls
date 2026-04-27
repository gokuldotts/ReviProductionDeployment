global class LeadInactivityBatch implements Database.Batchable<SObject>, Schedulable {

    global Database.QueryLocator start(Database.BatchableContext bc) {
        DateTime cutoff = DateTime.now().addMinutes(-15);
        return Database.getQueryLocator([
            SELECT Id FROM Lead
            WHERE  Inactivity_Timer_Active__c = true
            AND    Lead_Assignment_Time__c   <= :cutoff
            AND    IsConverted = false
            AND    Status = 'New'
            AND    Follow_up_Status__c = 'Not contacted to the customer'
        ]);
    }

    global void execute(Database.BatchableContext bc, List<Lead> scope) {
        LeadReassignmentHandler.processInactiveLeads();
    }

    global void finish(Database.BatchableContext bc) {
        // ✅ Reschedule itself 1 minute from now — only 1 job ever exists
        DateTime next = DateTime.now().addMinutes(1);
        String cron  = '0 ' + next.minute() + ' ' + next.hour() + ' ' + next.day() + ' ' + next.month() + ' ? ' + next.year();
        try {
            System.schedule('LeadInactivityJob'+System.now(), cron, new LeadInactivityBatch());
        } catch (Exception e) {
            System.debug('Reschedule error: ' + e.getMessage());
        }
    }

    global void execute(SchedulableContext sc) {
        Database.executeBatch(new LeadInactivityBatch(), 200);
    }

    // Run ONCE in Anonymous Apex: LeadInactivityBatch.scheduleMe();
    public static void scheduleMe() {
        DateTime next = DateTime.now().addMinutes(1);
        String cron  = '0 ' + next.minute() + ' ' + next.hour() + ' ' + next.day() + ' ' + next.month() + ' ? ' + next.year();
        try {
            System.schedule('LeadInactivityJob', cron, new LeadInactivityBatch());
        } catch (Exception e) {
            System.debug('Already scheduled: ' + e.getMessage());
        }
    }
}