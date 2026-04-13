@isTest
public class EventTriggerHelperTest {
    
    @testSetup
    static void setupTestData() {
        Lead leadWithEmail = new Lead(
            LastName = 'Test Lead',
            Company = 'Test Company',
            Email = 'testlead@example.com',
            Status = 'Open - Not Contacted'
        );
        insert leadWithEmail;
        
        Lead leadWithoutEmail = new Lead(
            LastName = 'Lead No Email',
            Company = 'Test Company',
            Status = 'Open - Not Contacted'
        );
        insert leadWithoutEmail;
        
        Event ev1 = new Event(
            Subject = 'Meeting',
            WhoId = leadWithEmail.Id,
            StartDateTime = System.now().addDays(1),
            EndDateTime = System.now().addDays(1).addHours(1)
        );
        insert ev1;
        
        Event ev2 = new Event(
            Subject = 'Meeting',
            WhoId = leadWithoutEmail.Id,
            StartDateTime = System.now().addDays(2),
            EndDateTime = System.now().addDays(2).addHours(1)
        );
        insert ev2;
        
        Event ev3 = new Event(
            Subject = 'Meeting',
            WhoId = leadWithoutEmail.Id,
            StartDateTime = System.now().addDays(2),
            EndDateTime = System.now().addDays(2).addHours(1)
        );
        insert ev3;
        
        
        ev1.EndDateTime = System.now().addDays(4).addHours(3);
        update ev1;
        delete ev3;
    }
    
    @isTest
    static void testSendEmailtoCustomer_Positive() {
        List<Event> evts = [SELECT Id, Subject, WhoId FROM Event];
        
        Test.startTest();
        EventTriggerHelper.sendEmailtoCustomer(evts);
        Test.stopTest();
        
        List<Messaging.SingleEmailMessage> sentEmails = Limits.getEmailInvocations() > 0 
            ? new List<Messaging.SingleEmailMessage>() : new List<Messaging.SingleEmailMessage>();
        
    }
}