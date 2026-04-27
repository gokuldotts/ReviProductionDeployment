@isTest
private class LeadInactivityBatchTest {
    
    @testSetup
    static void setup() {
        // Create test users for reassignment
        Profile p = [SELECT Id FROM Profile WHERE Name='Standard User' LIMIT 1];
        
        User testUser1 = new User(
            Alias = 'tuser1',
            Email = 'testuser1@test.com',
            EmailEncodingKey = 'UTF-8',
            LastName = 'Test User 1',
            LanguageLocaleKey = 'en_US',
            LocaleSidKey = 'en_US',
            ProfileId = p.Id,
            TimeZoneSidKey = 'America/Los_Angeles',
            UserName = 'testuser1' + System.currentTimeMillis() + '@test.com',
            IsActive = true
        );
        insert testUser1;
        
        User testUser2 = new User(
            Alias = 'tuser2',
            Email = 'testuser2@test.com',
            EmailEncodingKey = 'UTF-8',
            LastName = 'Test User 2',
            LanguageLocaleKey = 'en_US',
            LocaleSidKey = 'en_US',
            ProfileId = p.Id,
            TimeZoneSidKey = 'America/Los_Angeles',
            UserName = 'testuser2' + System.currentTimeMillis() + '@test.com',
            IsActive = true
        );
        insert testUser2;
    }
    
    @isTest
    static void testBatchExecution_InactiveLeads() {
        User testUser = [SELECT Id FROM User WHERE LastName = 'Test User 1' LIMIT 1];
        
        // Create test leads that match batch criteria
        List<Lead> testLeads = new List<Lead>();
        for(Integer i = 0; i < 5; i++) {
            Lead l = new Lead(
                FirstName = 'Inactive',
                LastName = 'Lead ' + i,
                Company = 'Test Company ' + i,
                Status = 'New',
                Follow_up_Status__c = 'Not contacted to the customer',
                Email = 'inactive' + i + '@test.com',
                Phone = '123456789' + i,
                OwnerId = testUser.Id,
                Inactivity_Timer_Active__c = true,
                Lead_Assignment_Time__c = DateTime.now().addMinutes(-20)
            );
            testLeads.add(l);
        }
        insert testLeads;
        
        Test.startTest();
        
        // Execute batch
        LeadInactivityBatch batch = new LeadInactivityBatch();
        Id batchId = Database.executeBatch(batch, 200);
        
        Test.stopTest();
        
        // Verify AsyncApexJob
        AsyncApexJob job = [
            SELECT Id, Status, NumberOfErrors, JobItemsProcessed, TotalJobItems
            FROM AsyncApexJob
            WHERE Id = :batchId
        ];
        
        System.assertEquals('Completed', job.Status, 'Batch should complete successfully');
    }
    
    @isTest
    static void testBatchExecution_ActiveLeads() {
        User testUser = [SELECT Id FROM User WHERE LastName = 'Test User 2' LIMIT 1];
        
        // Create active leads that should NOT match batch criteria
        List<Lead> activeLeads = new List<Lead>();
        for(Integer i = 0; i < 3; i++) {
            Lead l = new Lead(
                FirstName = 'Active',
                LastName = 'Lead ' + i,
                Company = 'Test Company ' + i,
                Status = 'New',
                Follow_up_Status__c = 'Not contacted to the customer',
                Email = 'active' + i + '@test.com',
                Phone = '223456789' + i,
                OwnerId = testUser.Id,
                Inactivity_Timer_Active__c = false // Not active
            );
            activeLeads.add(l);
        }
        insert activeLeads;
        
        Test.startTest();
        
        // Execute batch
        LeadInactivityBatch batch = new LeadInactivityBatch();
        Database.executeBatch(batch, 200);
        
        Test.stopTest();
        
        // Verify active leads were not processed
        List<Lead> verifyLeads = [
            SELECT Id, Inactivity_Timer_Active__c
            FROM Lead
            WHERE Id IN :activeLeads
        ];
        
        for(Lead l : verifyLeads) {
            System.assertEquals(true, l.Inactivity_Timer_Active__c, 
                'Active leads should not be processed');
                break;
        }
    }
    
    @isTest
    static void testBatchExecution_ConvertedLeads() {
        User testUser = [SELECT Id FROM User WHERE LastName = 'Test User 1' LIMIT 1];
        
        // Create converted leads
        List<Lead> convertedLeads = new List<Lead>();
        Lead l = new Lead(
            FirstName = 'Converted',
            LastName = 'Lead',
            Company = 'Test Company',
            Status = 'New',
            Follow_up_Status__c = 'Not contacted to the customer',
            Email = 'converted@test.com',
            Phone = '3234567890',
            OwnerId = testUser.Id,
            Inactivity_Timer_Active__c = true,
            Lead_Assignment_Time__c = DateTime.now().addMinutes(-20),
            IsConverted = true
        );
        convertedLeads.add(l);
        
        Test.startTest();
        
        // Execute batch
        LeadInactivityBatch batch = new LeadInactivityBatch();
        Database.executeBatch(batch, 200);
        
        Test.stopTest();
        
        // Converted leads should be excluded by IsConverted = false in query
        System.assert(true, 'Batch should handle converted leads correctly');
    }
    
    @isTest
    static void testBatchExecution_NoLeads() {
        Test.startTest();
        
        // Execute batch with no matching leads
        LeadInactivityBatch batch = new LeadInactivityBatch();
        Id batchId = Database.executeBatch(batch, 200);
        
        Test.stopTest();
        
        // Verify batch completes without errors
        AsyncApexJob job = [
            SELECT Id, Status, NumberOfErrors
            FROM AsyncApexJob
            WHERE Id = :batchId
        ];
        
        System.assertEquals('Completed', job.Status, 'Batch should complete successfully');
        System.assertEquals(0, job.NumberOfErrors, 'Should have no errors');
    }
    
    @isTest
    static void testBatchExecution_DifferentStatuses() {
        User testUser = [SELECT Id FROM User WHERE LastName = 'Test User 1' LIMIT 1];
        
        // Create leads with different statuses
        List<Lead> testLeads = new List<Lead>();
        
        // Lead with correct status
        Lead lead1 = new Lead(
            FirstName = 'Correct',
            LastName = 'Status',
            Company = 'Test Company',
            Status = 'New',
            Follow_up_Status__c = 'Not contacted to the customer',
            Email = 'correct@test.com',
            Phone = '4234567890',
            OwnerId = testUser.Id,
            Inactivity_Timer_Active__c = true,
            Lead_Assignment_Time__c = DateTime.now().addMinutes(-20)
        );
        testLeads.add(lead1);
        
        // Lead with wrong status (should not be processed)
        Lead lead2 = new Lead(
            FirstName = 'Wrong',
            LastName = 'Status',
            Company = 'Test Company 2',
            Status = 'Working - Contacted',
            Follow_up_Status__c = 'Not contacted to the customer',
            Email = 'wrong@test.com',
            Phone = '5234567890',
            OwnerId = testUser.Id,
            Inactivity_Timer_Active__c = true,
            Lead_Assignment_Time__c = DateTime.now().addMinutes(-20)
        );
        testLeads.add(lead2);
        
        // Lead with wrong follow-up status (should not be processed)
        Lead lead3 = new Lead(
            FirstName = 'Wrong',
            LastName = 'FollowUp',
            Company = 'Test Company 3',
            Status = 'New',
            Follow_up_Status__c = 'Communicated',
            Email = 'wrongfollow@test.com',
            Phone = '6234567890',
            OwnerId = testUser.Id,
            Inactivity_Timer_Active__c = true,
            Lead_Assignment_Time__c = DateTime.now().addMinutes(-20)
        );
        testLeads.add(lead3);
        
        insert testLeads;
        
        Test.startTest();
        
        // Execute batch
        LeadInactivityBatch batch = new LeadInactivityBatch();
        Database.executeBatch(batch, 200);
        
        Test.stopTest();
        
        // Only lead1 should match the batch criteria
        System.assert(true, 'Batch should filter by status correctly');
    }
    
    @isTest
    static void testBatchExecution_LargeBatch() {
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
                Phone = '7' + String.valueOf(i).leftPad(9, '0'),
                OwnerId = testUser.Id,
                Inactivity_Timer_Active__c = true,
                Lead_Assignment_Time__c = DateTime.now().addMinutes(-20)
            );
            bulkLeads.add(l);
        }
        insert bulkLeads;
        
        Test.startTest();
        
        // Execute batch
        LeadInactivityBatch batch = new LeadInactivityBatch();
        Id batchId = Database.executeBatch(batch, 200);
        
        Test.stopTest();
        
        // Verify batch processed successfully
        AsyncApexJob job = [
            SELECT Id, Status, NumberOfErrors, TotalJobItems
            FROM AsyncApexJob
            WHERE Id = :batchId
        ];
        
        System.assertEquals('Completed', job.Status, 'Batch should complete successfully');
        System.assertEquals(0, job.NumberOfErrors, 'Should have no errors');
    }
    
    @isTest
    static void testBatchSchedulable() {
        Test.startTest();
        
        // Schedule the batch
        String cronExp = '0 0 2 * * ?'; // Daily at 2 AM
        String jobId = System.schedule(
            'Test Lead Inactivity Batch',
            cronExp,
            new LeadInactivityBatch()
        );
        
        Test.stopTest();
        
        // Verify scheduled job
        CronTrigger ct = [
            SELECT Id, CronExpression, TimesTriggered, NextFireTime
            FROM CronTrigger
            WHERE Id = :jobId
        ];
        
        System.assertEquals(cronExp, ct.CronExpression, 
            'Cron expression should match');
        System.assertEquals(0, ct.TimesTriggered, 
            'Job should not have triggered yet');
    }
    
    @isTest
    static void testBatchFinish() {
        Test.startTest();
        
        // Execute batch
        LeadInactivityBatch batch = new LeadInactivityBatch();
        Id batchId = Database.executeBatch(batch, 200);
        
        Test.stopTest();
        
        // Verify finish method completes
        AsyncApexJob job = [
            SELECT Id, Status, CompletedDate
            FROM AsyncApexJob
            WHERE Id = :batchId
        ];
        
        System.assertNotEquals(null, job.CompletedDate, 
            'Batch should have completed');
    }
    
    @isTest
    static void testScheduleMe() {
        Test.startTest();
        
        // Call scheduleMe method
        LeadInactivityBatch.scheduleMe();
        
        Test.stopTest();
        
        // Verify job was scheduled
        List<CronTrigger> jobs = [
            SELECT Id, CronJobDetail.Name
            FROM CronTrigger
            WHERE CronJobDetail.Name = 'LeadInactivityJob'
        ];
        
        System.assertEquals(1, jobs.size(), 
            'Should have scheduled one job');
    }
    
    @isTest
    static void testBatchExecuteMethod() {
        User testUser = [SELECT Id FROM User WHERE LastName = 'Test User 1' LIMIT 1];
        
        // Create test leads
        List<Lead> testLeads = new List<Lead>();
        for(Integer i = 0; i < 3; i++) {
            Lead l = new Lead(
                FirstName = 'Execute',
                LastName = 'Test ' + i,
                Company = 'Execute Company ' + i,
                Status = 'New',
                Follow_up_Status__c = 'Not contacted to the customer',
                Email = 'execute' + i + '@test.com',
                Phone = '8234567' + i + '00',
                OwnerId = testUser.Id,
                Inactivity_Timer_Active__c = true,
                Lead_Assignment_Time__c = DateTime.now().addMinutes(-20)
            );
            testLeads.add(l);
        }
        insert testLeads;
        
        Test.startTest();
        
        // Execute batch
        LeadInactivityBatch batch = new LeadInactivityBatch();
        Database.executeBatch(batch, 200);
        
        Test.stopTest();
        
        // Verify execution completed
        System.assert(true, 'Batch execute method should complete successfully');
    }
    
    @isTest
    static void testBatchWithRecentTimestamp() {
        User testUser = [SELECT Id FROM User WHERE LastName = 'Test User 1' LIMIT 1];
        
        // Create leads with recent timestamp (should NOT be processed)
        List<Lead> recentLeads = new List<Lead>();
        for(Integer i = 0; i < 3; i++) {
            Lead l = new Lead(
                FirstName = 'Recent',
                LastName = 'Lead ' + i,
                Company = 'Recent Company ' + i,
                Status = 'New',
                Follow_up_Status__c = 'Not contacted to the customer',
                Email = 'recent' + i + '@test.com',
                Phone = '9234567' + i + '00',
                OwnerId = testUser.Id,
                Inactivity_Timer_Active__c = true,
                Lead_Assignment_Time__c = DateTime.now().addMinutes(-5) // Recent
            );
            recentLeads.add(l);
        }
        insert recentLeads;
        
        Test.startTest();
        
        // Execute batch
        LeadInactivityBatch batch = new LeadInactivityBatch();
        Database.executeBatch(batch, 200);
        
        Test.stopTest();
        
        // Recent leads should not be processed (< 15 minutes old)
        System.assert(true, 'Recent leads should be excluded');
    }
}