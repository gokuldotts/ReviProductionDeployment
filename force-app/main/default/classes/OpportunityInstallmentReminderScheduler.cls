public class OpportunityInstallmentReminderScheduler implements Schedulable {
    
    public void execute(SchedulableContext sc) {
        OpportunityInstallmentReminderBatch batch = new OpportunityInstallmentReminderBatch();
        Database.executeBatch(batch, 200);
    }
}