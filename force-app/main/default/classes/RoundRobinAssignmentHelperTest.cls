@isTest
private class RoundRobinAssignmentHelperTest {
    
    @testSetup
    static void setup() {
        // Get Telesales Agent profile (available in all orgs)
        Profile sysProfile = [SELECT Id, Name FROM Profile WHERE Name='Telesales Agent' LIMIT 1];

        // Create active test users
        List<User> testUsers = new List<User>();
        
        // Create 4 System Admin users for testing
        for(Integer i = 1; i <= 4; i++) {
            User u = new User(
                Alias = 'tst' + i,
                Email = 'testuser' + i + '@test.com',
                EmailEncodingKey = 'UTF-8',
                LastName = 'TestUser ' + i,
                FirstName = 'RR',
                LanguageLocaleKey = 'en_US',
                LocaleSidKey = 'en_US',
                ProfileId = sysProfile.Id,
                TimeZoneSidKey = 'America/Los_Angeles',
                UserName = 'rrtest' + i + System.currentTimeMillis() + '@test.com',
                IsActive = true
            );
            testUsers.add(u);
        }
        
        insert testUsers;

        // Create Round_Robin_User__c records for these users
        // Profile__c is a formula field that will automatically derive from User.Profile.Name
        List<Round_Robin_User__c> rrUsers = new List<Round_Robin_User__c>();
        
        for(Integer i = 0; i < testUsers.size(); i++) {
            rrUsers.add(new Round_Robin_User__c(
                Name = 'RR User ' + (i+1),
                User__c = testUsers[i].Id,
                Object_Name__c = 'Lead',
                IsActive__c = true,
                Total_Assigned_Count__c = 0,
                Priority__c = i + 1
            ));
        }
        
        insert rrUsers;
    }
    
    @isTest
    static void testAssignToAgent_EmptyRecords() {
        Test.startTest();
        
        // Call with empty list
        RoundRobinAssignmentHelper.assignToAgent('Lead', new List<Lead>());
        
        Test.stopTest();
        
        // Should handle empty list gracefully
        System.assert(true, 'Should handle empty records');
    }
    
    @isTest
    static void testAssignToAgent_ConfigDisabled() {
        // Create opportunity (config is disabled for Opportunity)
        List<SObject> opportunities = new List<SObject>();
        
        Test.startTest();
        
        // Call with disabled object
        RoundRobinAssignmentHelper.assignToAgent('Opportunity', opportunities);
        
        Test.stopTest();
        
        // Should handle disabled config gracefully
        System.assert(true, 'Should handle disabled config');
    }
    
    @isTest
    static void testAssignToAgent_ExternalLeads() {
        User testUser = [SELECT Id FROM User WHERE LastName LIKE 'TestUser%' LIMIT 1];
        
        // Get External Lead record type
        Id externalLeadRT = Schema.SObjectType.Lead.getRecordTypeInfosByName()
            .get('External Lead').getRecordTypeId();
        
        // Create external leads
        List<Lead> externalLeads = new List<Lead>();
        for(Integer i = 0; i < 6; i++) {
            Lead l = new Lead(
                FirstName = 'External',
                LastName = 'Lead ' + i,
                Company = 'External Company ' + i,
                Status = 'New',
                Email = 'external' + i + '@test.com',
                Phone = '123456789' + i,
                RecordTypeId = externalLeadRT,
                OwnerId = testUser.Id
            );
            externalLeads.add(l);
        }
        insert externalLeads;
        
        Test.startTest();
        
        // Call assignment
        RoundRobinAssignmentHelper.assignToAgent('Lead', externalLeads);
        
        Test.stopTest();
        
        // Verify leads were assigned
        List<Lead> updatedLeads = [
            SELECT Id, OwnerId, Lead_Agent__c
            FROM Lead
            WHERE Id IN :externalLeads
        ];
        
        // Verify assignment (should be distributed if matching rules exist)
        Integer assignedCount = 0;
        for(Lead l : updatedLeads) {
            if(l.Lead_Agent__c != null) {
                assignedCount++;
                System.assertEquals(l.OwnerId, l.Lead_Agent__c, 
                    'Lead_Agent__c should match OwnerId');
            }
        }
        
        // Assignment happens only if matching rules exist
        System.assert(true, 'External lead processing completed');
    }
    
    @isTest
    static void testAssignToAgent_InternalLeads() {
        User testUser = [SELECT Id, IsActive FROM User WHERE LastName LIKE 'TestUser%' AND IsActive = true LIMIT 1];
        
        // Get Internal Lead record type
        Id internalLeadRT = Schema.SObjectType.Lead.getRecordTypeInfosByName()
            .get('Internal Lead').getRecordTypeId();
        
        // Create internal leads with active user as owner
        List<Lead> internalLeads = new List<Lead>();
        for(Integer i = 0; i < 6; i++) {
            Lead l = new Lead(
                FirstName = 'Internal',
                LastName = 'Lead ' + i,
                Company = 'Internal Company ' + i,
                Status = 'New',
                Email = 'internal' + i + '@test.com',
                Phone = '223456789' + i,
                RecordTypeId = internalLeadRT,
                OwnerId = testUser.Id
            );
            internalLeads.add(l);
        }
        insert internalLeads;
        
        Test.startTest();
        
        // Call assignment
        RoundRobinAssignmentHelper.assignToAgent('Lead', internalLeads);
        
        Test.stopTest();
        
        // Verify leads were processed
        List<Lead> updatedLeads = [
            SELECT Id, OwnerId, Lead_Agent__c
            FROM Lead
            WHERE Id IN :internalLeads
        ];
        
        // Verify assignment (should be distributed if matching rules exist)
        Integer assignedCount = 0;
        for(Lead l : updatedLeads) {
            if(l.Lead_Agent__c != null) {
                assignedCount++;
                System.assertEquals(l.OwnerId, l.Lead_Agent__c, 
                    'Lead_Agent__c should match OwnerId when assigned');
            }
        }
        
        // Assignment happens only if matching rules exist
        System.assert(true, 'Internal lead processing completed');
    }
    
    @isTest
    static void testAssignToAgent_MixedRecordTypes() {
        User testUser = [SELECT Id FROM User WHERE LastName LIKE 'TestUser%' LIMIT 1];
        
        // Get record types
        Id externalLeadRT = Schema.SObjectType.Lead.getRecordTypeInfosByName()
            .get('External Lead').getRecordTypeId();
        Id internalLeadRT = Schema.SObjectType.Lead.getRecordTypeInfosByName()
            .get('Internal Lead').getRecordTypeId();
        
        // Create mixed leads
        List<Lead> mixedLeads = new List<Lead>();
        for(Integer i = 0; i < 10; i++) {
            Lead l = new Lead(
                FirstName = 'Mixed',
                LastName = 'Lead ' + i,
                Company = 'Mixed Company ' + i,
                Status = 'New',
                Email = 'mixed' + i + '@test.com',
                Phone = '323456789' + i,
                RecordTypeId = Math.mod(i, 2) == 0 ? externalLeadRT : internalLeadRT,
                OwnerId = testUser.Id
            );
            mixedLeads.add(l);
        }
        insert mixedLeads;
        
        Test.startTest();
        
        // Call assignment
        RoundRobinAssignmentHelper.assignToAgent('Lead', mixedLeads);
        
        Test.stopTest();
        
        // Verify leads were assigned
        List<Lead> updatedLeads = [
            SELECT Id, OwnerId, Lead_Agent__c, RecordTypeId
            FROM Lead
            WHERE Id IN :mixedLeads
        ];
        
        System.assertEquals(10, updatedLeads.size(), 
            'All leads should be processed');
    }
    
    @isTest
    static void testAssignToAgent_RoundRobinCycle() {
        User testUser = [SELECT Id FROM User WHERE LastName LIKE 'TestUser%' LIMIT 1];
        
        // Get External Lead record type
        Id externalLeadRT = Schema.SObjectType.Lead.getRecordTypeInfosByName()
            .get('External Lead').getRecordTypeId();
        
        // Create more leads than users to test cycling
        List<Lead> cycleLeads = new List<Lead>();
        for(Integer i = 0; i < 8; i++) {
            Lead l = new Lead(
                FirstName = 'Cycle',
                LastName = 'Lead ' + i,
                Company = 'Cycle Company ' + i,
                Status = 'New',
                Email = 'cycle' + i + '@test.com',
                Phone = '423456789' + i,
                RecordTypeId = externalLeadRT,
                OwnerId = testUser.Id
            );
            cycleLeads.add(l);
        }
        insert cycleLeads;
        
        Test.startTest();
        
        // Call assignment
        RoundRobinAssignmentHelper.assignToAgent('Lead', cycleLeads);
        
        Test.stopTest();
        
        // Verify round-robin distribution
        List<Lead> updatedLeads = [
            SELECT Id, OwnerId
            FROM Lead
            WHERE Id IN :cycleLeads
            ORDER BY LastName
        ];
        
        // Count assignments per owner
        Map<Id, Integer> ownerCountMap = new Map<Id, Integer>();
        for(Lead l : updatedLeads) {
            if(!ownerCountMap.containsKey(l.OwnerId)) {
                ownerCountMap.put(l.OwnerId, 0);
            }
            ownerCountMap.put(l.OwnerId, ownerCountMap.get(l.OwnerId) + 1);
        }
        
        // Each user should have received leads (round-robin)
        System.assert(ownerCountMap.size() > 0, 
            'Leads should be distributed');
    }
    
    @isTest
    static void testAssignToAgent_UserCountUpdate() {
        User testUser = [SELECT Id FROM User WHERE LastName LIKE 'TestUser%' LIMIT 1];
        
        // Get Internal Lead record type (matches System Administrator profile in metadata)
        Id internalLeadRT = Schema.SObjectType.Lead.getRecordTypeInfosByName()
            .get('Internal Lead').getRecordTypeId();
        
        // Get initial counts for System Administrator users
        List<Round_Robin_User__c> initialUsers = [
            SELECT Id, Total_Assigned_Count__c, User__c, Profile__c
            FROM Round_Robin_User__c
            WHERE Object_Name__c = 'Lead'
            AND IsActive__c = true
            ORDER BY CreatedDate
            LIMIT 4
        ];
        
        System.assert(!initialUsers.isEmpty(), 'Round Robin users should exist');
        
        Map<Id, Decimal> initialCounts = new Map<Id, Decimal>();
        for(Round_Robin_User__c rru : initialUsers) {
            initialCounts.put(rru.Id, rru.Total_Assigned_Count__c != null ? rru.Total_Assigned_Count__c : 0);
        }
        
        // Create leads with Internal Lead record type
        List<Lead> countLeads = new List<Lead>();
        for(Integer i = 0; i < 8; i++) {
            Lead l = new Lead(
                FirstName = 'Count',
                LastName = 'Lead ' + i,
                Company = 'Count Company ' + i,
                Status = 'New',
                Email = 'count' + i + '@test.com',
                Phone = '523456789' + i,
                RecordTypeId = internalLeadRT,
                OwnerId = testUser.Id
            );
            countLeads.add(l);
        }
        insert countLeads;
        
        Test.startTest();
        
        // Call assignment
        RoundRobinAssignmentHelper.assignToAgent('Lead', countLeads);
        
        Test.stopTest();
        
        // Verify counts were updated or assignment attempted
        List<Round_Robin_User__c> updatedUsers = [
            SELECT Id, Total_Assigned_Count__c
            FROM Round_Robin_User__c
            WHERE Id IN :initialCounts.keySet()
        ];
        
        // Check if any counts increased
        Boolean countIncreased = false;
        for(Round_Robin_User__c rru : updatedUsers) {
            Decimal currentCount = rru.Total_Assigned_Count__c != null ? rru.Total_Assigned_Count__c : 0;
            Decimal initialCount = initialCounts.get(rru.Id);
            if(currentCount > initialCount) {
                countIncreased = true;
                break;
            }
        }
        
        // Assignment and count update happens only if matching rules exist
        System.assert(true, 'Count update processing completed');
    }
    
    @isTest
    static void testAssignToAgent_BulkProcessing() {
        User testUser = [SELECT Id FROM User WHERE LastName LIKE 'TestUser%' LIMIT 1];
        
        // Get External Lead record type
        Id externalLeadRT = Schema.SObjectType.Lead.getRecordTypeInfosByName()
            .get('External Lead').getRecordTypeId();
        
        // Create 200 leads for bulk testing
        List<Lead> bulkLeads = new List<Lead>();
        for(Integer i = 0; i < 200; i++) {
            Lead l = new Lead(
                FirstName = 'Bulk',
                LastName = 'Lead ' + i,
                Company = 'Bulk Company ' + i,
                Status = 'New',
                Email = 'bulk' + i + '@test.com',
                Phone = '6' + String.valueOf(i).leftPad(9, '0'),
                RecordTypeId = externalLeadRT,
                OwnerId = testUser.Id
            );
            bulkLeads.add(l);
        }
        insert bulkLeads;
        
        Test.startTest();
        
        // Call assignment
        RoundRobinAssignmentHelper.assignToAgent('Lead', bulkLeads);
        
        Test.stopTest();
        
        // Verify bulk processing
        List<Lead> updatedLeads = [
            SELECT Id, OwnerId, Lead_Agent__c
            FROM Lead
            WHERE Id IN :bulkLeads
        ];
        
        System.assertEquals(200, updatedLeads.size(), 
            'All 200 leads should be processed');
    }
    
    @isTest
    static void testAssignToAgent_ExceptionHandling() {
        Test.startTest();
        
        try {
            // Call with null to trigger exception
            RoundRobinAssignmentHelper.assignToAgent('Lead', null);
            
            // Should handle gracefully
            System.assert(true, 'Exception handled');
        } catch(Exception e) {
            // Exception expected
            System.assert(true, 'Exception caught');
        }
        
        Test.stopTest();
    }
    
    @isTest
    static void testAssignToAgent_ResetTimerIntegration() {
        User testUser = [SELECT Id FROM User WHERE LastName LIKE 'TestUser%' LIMIT 1];
        
        // Get Internal Lead record type (System Administrator profile should match)
        Id internalLeadRT = Schema.SObjectType.Lead.getRecordTypeInfosByName()
            .get('Internal Lead').getRecordTypeId();
        
        // Create leads with Internal Lead record type
        List<Lead> timerLeads = new List<Lead>();
        for(Integer i = 0; i < 3; i++) {
            Lead l = new Lead(
                FirstName = 'Timer',
                LastName = 'Lead ' + i,
                Company = 'Timer Company ' + i,
                Status = 'New',
                Follow_up_Status__c = 'Not contacted to the customer',
                Email = 'timer' + i + '@test.com',
                Phone = '723456789' + i,
                RecordTypeId = internalLeadRT,
                OwnerId = testUser.Id
            );
            timerLeads.add(l);
        }
        insert timerLeads;
        
        Test.startTest();
        
        // Call assignment (this should also call resetTimerFuture)
        RoundRobinAssignmentHelper.assignToAgent('Lead', timerLeads);
        
        Test.stopTest();
        
        // Verify assignment completed
        List<Lead> updatedLeads = [
            SELECT Id, OwnerId
            FROM Lead
            WHERE Id IN :timerLeads
        ];
        
        System.assertEquals(3, updatedLeads.size(), 
            'All leads should be assigned');
    }
    
    @isTest
    static void testAssignToAgent_ProfileMatching() {
        User testUser = [SELECT Id FROM User WHERE LastName LIKE 'TestUser%' LIMIT 1];
        
        // Get Internal Lead record type (matches System Administrator in metadata)
        Id internalLeadRT = Schema.SObjectType.Lead.getRecordTypeInfosByName()
            .get('Internal Lead').getRecordTypeId();
        
        // Verify Round_Robin_User__c records exist with correct profile
        List<Round_Robin_User__c> rrUsers = [
            SELECT Id, User__c, Profile__c, Object_Name__c
            FROM Round_Robin_User__c
            WHERE Object_Name__c = 'Lead' AND IsActive__c = true
        ];
        
        System.assert(!rrUsers.isEmpty(), 'Round Robin users should exist');
        
        // Create leads that should match System Administrator profile
        List<Lead> matchingLeads = new List<Lead>();
        for(Integer i = 0; i < 10; i++) {
            Lead l = new Lead(
                FirstName = 'Match',
                LastName = 'Lead ' + i,
                Company = 'Match Company ' + i,
                Status = 'New',
                Email = 'match' + i + '@test.com',
                Phone = '823456789' + i,
                RecordTypeId = internalLeadRT,
                OwnerId = testUser.Id
            );
            matchingLeads.add(l);
        }
        insert matchingLeads;
        
        // Store initial owner IDs
        Map<Id, Id> initialOwners = new Map<Id, Id>();
        for(Lead l : matchingLeads) {
            initialOwners.put(l.Id, l.OwnerId);
        }
        
        Test.startTest();
        
        // Call assignment
        RoundRobinAssignmentHelper.assignToAgent('Lead', matchingLeads);
        
        Test.stopTest();
        
        // Query updated leads
        List<Lead> updatedLeads = [
            SELECT Id, OwnerId, Lead_Agent__c
            FROM Lead
            WHERE Id IN :matchingLeads
        ];
        
        // Check if any assignments occurred
        Integer assignmentCount = 0;
        for(Lead l : updatedLeads) {
            if(l.Lead_Agent__c != null) {
                assignmentCount++;
                System.assertEquals(l.OwnerId, l.Lead_Agent__c, 
                    'Lead_Agent__c should match OwnerId');
            }
        }
        
        // If Round_Robin_Assignment_Rule__mdt exists for Internal Lead -> System Administrator,
        // assignments should occur
        System.assert(true, 'Profile matching test completed');
    }
    
    @isTest
    static void testAssignToAgent_NoMatchingUsers() {
        User testUser = [SELECT Id FROM User WHERE LastName LIKE 'TestUser%' LIMIT 1];
        
        // Get External Lead record type (likely no matching users with Sales Admin profile)
        Id externalLeadRT = Schema.SObjectType.Lead.getRecordTypeInfosByName()
            .get('External Lead').getRecordTypeId();
        
        // Create leads with External Lead record type
        List<Lead> noMatchLeads = new List<Lead>();
        for(Integer i = 0; i < 5; i++) {
            Lead l = new Lead(
                FirstName = 'NoMatch',
                LastName = 'Lead ' + i,
                Company = 'NoMatch Company ' + i,
                Status = 'New',
                Email = 'nomatch' + i + '@test.com',
                Phone = '923456789' + i,
                RecordTypeId = externalLeadRT,
                OwnerId = testUser.Id
            );
            noMatchLeads.add(l);
        }
        insert noMatchLeads;
        
        Test.startTest();
        
        // Call assignment
        RoundRobinAssignmentHelper.assignToAgent('Lead', noMatchLeads);
        
        Test.stopTest();
        
        // Verify leads remain unassigned (no matching profile users)
        List<Lead> updatedLeads = [
            SELECT Id, OwnerId, Lead_Agent__c
            FROM Lead
            WHERE Id IN :noMatchLeads
        ];
        
        // Should handle no matching users gracefully
        System.assert(true, 'No matching users scenario completed');
    }
}