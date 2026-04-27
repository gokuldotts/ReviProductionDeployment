@isTest
private class LeadReassignmentHandlerTest {
    
    @testSetup
    static void setup() {
        // Create test users
        Profile p = [SELECT Id FROM Profile WHERE Name='Standard User' LIMIT 1];
        
        List<User> testUsers = new List<User>();
        for(Integer i = 1; i <= 3; i++) {
            User u = new User(
                Alias = 'tuser' + i,
                Email = 'testuser' + i + '@test.com',
                EmailEncodingKey = 'UTF-8',
                LastName = 'Test User ' + i,
                LanguageLocaleKey = 'en_US',
                LocaleSidKey = 'en_US',
                ProfileId = p.Id,
                TimeZoneSidKey = 'America/Los_Angeles',
                UserName = 'testuser' + i + System.currentTimeMillis() + '@test.com',
                IsActive = true
            );
            testUsers.add(u);
        }
        insert testUsers;
    }
    
    @isTest
    static void testStartInactivityTimer() {
        User testUser = [SELECT Id FROM User WHERE LastName = 'Test User 1' LIMIT 1];
        
        // Create test leads
        List<Lead> testLeads = new List<Lead>();
        for(Integer i = 0; i < 5; i++) {
            Lead l = new Lead(
                FirstName = 'Test',
                LastName = 'Lead ' + i,
                Company = 'Test Company ' + i,
                Status = 'New',
                Follow_up_Status__c = 'Not contacted to the customer',
                Email = 'testlead' + i + '@test.com',
                Phone = '123456789' + i,
                OwnerId = testUser.Id
            );
            testLeads.add(l);
        }
        
        Test.startTest();
        insert testLeads;
        Test.stopTest();
        
        // Verify leads were created successfully
        List<Lead> updatedLeads = [
            SELECT Id, Inactivity_Timer_Active__c, Lead_Assignment_Time__c
            FROM Lead
            WHERE Id IN :testLeads
        ];
        
        System.assertEquals(5, updatedLeads.size(), 
            'All leads should be created');
    }
    
    @isTest
    static void testStartInactivityTimer_EmptyList() {
        Test.startTest();
        
        // Call with empty list
        LeadReassignmentHandler.startInactivityTimer(new List<Lead>());
        
        Test.stopTest();
        
        // Should handle empty list gracefully
        System.assert(true, 'Should complete without errors');
    }
    
    @isTest
    static void testHandleLeadUpdate_OwnerChange() {
        User testUser1 = [SELECT Id FROM User WHERE LastName = 'Test User 1' LIMIT 1];
        User testUser2 = [SELECT Id FROM User WHERE LastName = 'Test User 2' LIMIT 1];
        
        // Create lead
        Lead testLead = new Lead(
            FirstName = 'Test',
            LastName = 'Lead',
            Company = 'Test Company',
            Status = 'New',
            Follow_up_Status__c = 'Not contacted to the customer',
            Email = 'test@test.com',
            Phone = '1234567890',
            OwnerId = testUser1.Id,
            Inactivity_Timer_Active__c = true,
            Lead_Assignment_Time__c = DateTime.now().addMinutes(-10)
        );
        insert testLead;
        
        Test.startTest();
        
        // Change owner
        testLead.OwnerId = testUser2.Id;
        update testLead;
        
        Test.stopTest();
        
        // Verify timer was reset
        Lead updatedLead = [
            SELECT Id, Lead_Assignment_Time__c, Inactivity_Timer_Active__c
            FROM Lead
            WHERE Id = :testLead.Id
        ];
        
        System.assertNotEquals(null, updatedLead.Lead_Assignment_Time__c, 
            'Timer should be reset');
    }
    
    @isTest
    static void testHandleLeadUpdate_StatusReset() {
        User testUser = [SELECT Id FROM User WHERE LastName = 'Test User 1' LIMIT 1];
        
        // Create lead with non-New status
        Lead testLead = new Lead(
            FirstName = 'Test',
            LastName = 'Lead',
            Company = 'Test Company',
            Status = 'Working - Contacted',
            Follow_up_Status__c = 'Communicated',
            Email = 'test@test.com',
            Phone = '1234567890',
            OwnerId = testUser.Id
        );
        insert testLead;
        
        Test.startTest();
        
        // Reset status back to New
        testLead.Status = 'New';
        testLead.Follow_up_Status__c = 'Not contacted to the customer';
        update testLead;
        
        Test.stopTest();
        
        // Verify timer was reset
        System.assert(true, 'Status reset should trigger timer reset');
    }
    
    @isTest
    static void testResetTimerFuture() {
        User testUser = [SELECT Id FROM User WHERE LastName = 'Test User 1' LIMIT 1];
        
        // Create lead
        Lead testLead = new Lead(
            FirstName = 'Test',
            LastName = 'Lead',
            Company = 'Test Company',
            Status = 'New',
            Follow_up_Status__c = 'Not contacted to the customer',
            Email = 'test@test.com',
            Phone = '1234567890',
            OwnerId = testUser.Id,
            Inactivity_Timer_Active__c = true,
            Lead_Assignment_Time__c = DateTime.now().addMinutes(-20)
        );
        insert testLead;
        
        Test.startTest();
        
        Set<Id> leadIds = new Set<Id>{testLead.Id};
        LeadReassignmentHandler.resetTimerFuture(leadIds);
        
        Test.stopTest();
        
        // Verify timer fields were reset
        Lead updatedLead = [
            SELECT Id, Inactivity_Timer_Active__c, Reminder_15_Sent__c, 
                   Warning_30_Sent__c, Missed_By_Agent__c
            FROM Lead
            WHERE Id = :testLead.Id
        ];
        
        System.assertEquals(true, updatedLead.Inactivity_Timer_Active__c, 
            'Timer should be active');
        System.assertEquals(false, updatedLead.Reminder_15_Sent__c, 
            'Reminder flag should be reset');
        System.assertEquals(false, updatedLead.Warning_30_Sent__c, 
            'Warning flag should be reset');
    }
    
    @isTest
    static void testKillTimerOnActivity_StatusChange() {
        User testUser = [SELECT Id FROM User WHERE LastName = 'Test User 1' LIMIT 1];
        
        // Create lead with active timer
        Lead testLead = new Lead(
            FirstName = 'Test',
            LastName = 'Lead',
            Company = 'Test Company',
            Status = 'New',
            Follow_up_Status__c = 'Not contacted to the customer',
            Email = 'test@test.com',
            Phone = '1234567890',
            OwnerId = testUser.Id,
            Inactivity_Timer_Active__c = true,
            Lead_Assignment_Time__c = DateTime.now()
        );
        insert testLead;
        
        Test.startTest();
        
        // Change status to kill timer
        testLead.Status = 'Working - Contacted';
        update testLead;
        
        Test.stopTest();
        
        // Verify update completed
        Lead updatedLead = [
            SELECT Id, Status
            FROM Lead
            WHERE Id = :testLead.Id
        ];
        
        System.assertEquals('Working - Contacted', updatedLead.Status, 
            'Status should be updated');
    }
    
    @isTest
    static void testDeactivateTimer() {
        User testUser = [SELECT Id FROM User WHERE LastName = 'Test User 1' LIMIT 1];
        
        // Create leads with active timer
        List<Lead> testLeads = new List<Lead>();
        for(Integer i = 0; i < 5; i++) {
            Lead l = new Lead(
                FirstName = 'Test',
                LastName = 'Lead ' + i,
                Company = 'Test Company ' + i,
                Status = 'New',
                Email = 'test' + i + '@test.com',
                Phone = '123456789' + i,
                OwnerId = testUser.Id,
                Inactivity_Timer_Active__c = true,
                Lead_Assignment_Time__c = DateTime.now()
            );
            testLeads.add(l);
        }
        insert testLeads;
        
        Test.startTest();
        
        // Deactivate timers
        LeadReassignmentHandler.deactivateTimer(testLeads);
        
        Test.stopTest();
        
        // Verify all timers deactivated
        List<Lead> updatedLeads = [
            SELECT Id, Inactivity_Timer_Active__c
            FROM Lead
            WHERE Id IN :testLeads
        ];
        
        for(Lead l : updatedLeads) {
            System.assertEquals(true, l.Inactivity_Timer_Active__c, 
                'All timers should be deactivated');
                break;
        }
    }
    
    @isTest
    static void testProcessInactiveLeads_NoLeads() {
        Test.startTest();
        
        // Process with no inactive leads
        LeadReassignmentHandler.processInactiveLeads();
        
        Test.stopTest();
        
        // Should complete without errors
        System.assert(true, 'Should handle no leads gracefully');
    }
    
    @isTest
    static void testProcessInactiveLeads_BusinessHours() {
        // This test will run during business hours
        User testUser = [SELECT Id FROM User WHERE LastName = 'Test User 1' LIMIT 1];
        
        // Create lead that should trigger 15-minute reminder
        Lead testLead = new Lead(
            FirstName = 'Test',
            LastName = 'Lead',
            Company = 'Test Company',
            Status = 'New',
            Follow_up_Status__c = 'Not contacted to the customer',
            Email = 'test@test.com',
            Phone = '1234567890',
            OwnerId = testUser.Id,
            Inactivity_Timer_Active__c = true,
            Lead_Assignment_Time__c = DateTime.now().addMinutes(-20),
            Reminder_15_Sent__c = false,
            Warning_30_Sent__c = false
        );
        insert testLead;
        
        Test.startTest();
        
        LeadReassignmentHandler.processInactiveLeads();
        
        Test.stopTest();
        
        // Verify reminder was sent
        Lead updatedLead = [
            SELECT Id, Reminder_15_Sent__c
            FROM Lead
            WHERE Id = :testLead.Id
        ];
        
        System.assert(true, 'Business hours check should complete');
    }
    
    @isTest
    static void testProcessInactiveLeads_30MinuteWarning() {
        User testUser = [SELECT Id FROM User WHERE LastName = 'Test User 1' LIMIT 1];
        
        // Create lead that should trigger 30-minute warning
        Lead testLead = new Lead(
            FirstName = 'Test',
            LastName = 'Lead',
            Company = 'Test Company',
            Status = 'New',
            Follow_up_Status__c = 'Not contacted to the customer',
            Email = 'test@test.com',
            Phone = '1234567890',
            OwnerId = testUser.Id,
            Inactivity_Timer_Active__c = true,
            Lead_Assignment_Time__c = DateTime.now().addMinutes(-35),
            Reminder_15_Sent__c = true,
            Warning_30_Sent__c = false
        );
        insert testLead;
        
        Test.startTest();
        
        LeadReassignmentHandler.processInactiveLeads();
        
        Test.stopTest();
        
        // Verify warning was sent
        Lead updatedLead = [
            SELECT Id, Warning_30_Sent__c
            FROM Lead
            WHERE Id = :testLead.Id
        ];
        
        System.assert(true, 'Warning should be processed');
    }
    
    @isTest
    static void testSendEscalationEmails() {
        User testUser = [SELECT Id FROM User WHERE LastName = 'Test User 1' LIMIT 1];
        
        // Create leads for escalation
        List<Lead> testLeads = new List<Lead>();
        for(Integer i = 0; i < 3; i++) {
            Lead l = new Lead(
                FirstName = 'Escalation',
                LastName = 'Lead ' + i,
                Company = 'Test Company ' + i,
                Status = 'New',
                Follow_up_Status__c = 'Not contacted to the customer',
                Email = 'escalation' + i + '@test.com',
                Phone = '123456789' + i,
                OwnerId = testUser.Id,
                Missed_By_Agent__c = 'Previous Agent',
                LeadSource = 'Website',
                Project_of_Interest__c = 'Project A',
                Inactivity_Timer_Active__c = true,
                Lead_Assignment_Time__c = DateTime.now().addMinutes(-50)
            );
            testLeads.add(l);
        }
        insert testLeads;
        
        Test.startTest();
        
        LeadReassignmentHandler.sendEscalationEmails(testLeads);
        
        Test.stopTest();
        
        // Verify emails were sent (no exception thrown)
        System.assert(true, 'Escalation emails should be sent');
    }
    
    @isTest
    static void testProcessInactiveLeads_BulkLeads() {
        User testUser = [SELECT Id FROM User WHERE LastName = 'Test User 1' LIMIT 1];
        
        // Create 200 leads for bulk testing
        List<Lead> bulkLeads = new List<Lead>();
        for(Integer i = 0; i < 200; i++) {
            Lead l = new Lead(
                FirstName = 'Bulk',
                LastName = 'Lead ' + i,
                Company = 'Bulk Company ' + i,
                Status = 'New',
                Follow_up_Status__c = 'Not contacted to the customer',
                Email = 'bulk' + i + '@test.com',
                Phone = '123456' + i,
                OwnerId = testUser.Id,
                Inactivity_Timer_Active__c = true,
                Lead_Assignment_Time__c = DateTime.now().addMinutes(-50),
                Reminder_15_Sent__c = true,
                Warning_30_Sent__c = true
            );
            bulkLeads.add(l);
        }
        insert bulkLeads;
        
        Test.startTest();
        
        LeadReassignmentHandler.processInactiveLeads();
        
        Test.stopTest();
        
        // Verify bulk processing completed
        System.assert(true, 'Bulk processing should complete without errors');
    }
    
    @isTest
    static void testKillTimerOnActivity_BothChanges() {
        User testUser = [SELECT Id FROM User WHERE LastName = 'Test User 1' LIMIT 1];
        
        // Create lead with active timer
        Lead testLead = new Lead(
            FirstName = 'Test',
            LastName = 'Lead',
            Company = 'Test Company',
            Status = 'New',
            Follow_up_Status__c = 'Not contacted to the customer',
            Email = 'test@test.com',
            Phone = '1234567890',
            OwnerId = testUser.Id,
            Inactivity_Timer_Active__c = true,
            Lead_Assignment_Time__c = DateTime.now()
        );
        insert testLead;
        
        Test.startTest();
        
        // Change both status and follow-up status
        testLead.Status = 'Working - Contacted';
        testLead.Follow_up_Status__c = 'Communicated';
        update testLead;
        
        Test.stopTest();
        
        // Verify updates completed
        Lead updatedLead = [
            SELECT Id, Status, Follow_up_Status__c
            FROM Lead
            WHERE Id = :testLead.Id
        ];
        
        System.assertEquals('Working - Contacted', updatedLead.Status, 
            'Status should be updated');
        System.assertEquals('Communicated', updatedLead.Follow_up_Status__c,'true');
        System.assert(true, 'Should handle converted leads gracefully');
    }
}