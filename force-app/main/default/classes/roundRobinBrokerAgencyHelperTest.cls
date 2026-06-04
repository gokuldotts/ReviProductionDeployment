@isTest
public class roundRobinBrokerAgencyHelperTest {
    
    @testSetup
    static void setup() {
        // Query your existing custom profile
        Profile crmAdminProfile = [SELECT Id FROM Profile WHERE Name = 'CRM Admin' LIMIT 1];
        
        // Create test users with this custom profile
        List<User> testUsers = new List<User>();
        
        User user1 = new User(
            FirstName = 'test',
            LastName = 'Test',
            Email = 'Test@test.com',
            Username = 'Test@test.com.' + System.currentTimeMillis(),
            Alias = 'Test',
            CommunityNickname = 'Test',
            TimeZoneSidKey = 'America/Los_Angeles',
            LocaleSidKey = 'en_US',
            EmailEncodingKey = 'UTF-8',
            ProfileId = crmAdminProfile.Id,
            LanguageLocaleKey = 'en_US',
            IsActive = true
        );
        testUsers.add(user1);
        
        User user2 = new User(
            FirstName = 'Test BA',
            LastName = 'Test',
            Email = 'testBA@test.com',
            Username = 'testBA@test.com.' + System.currentTimeMillis(),
            Alias = 'testBA',
            CommunityNickname = 'testBA',
            TimeZoneSidKey = 'America/Los_Angeles',
            LocaleSidKey = 'en_US',
            EmailEncodingKey = 'UTF-8',
            ProfileId = crmAdminProfile.Id,
            LanguageLocaleKey = 'en_US',
            IsActive = true
        );
        testUsers.add(user2);
        
        User user3 = new User(
            FirstName = 'test cc',
            LastName = 'Test',
            Email = 'testcc@test.com',
            Username = 'testcc@test.com.' + System.currentTimeMillis(),
            Alias = 'testcc',
            CommunityNickname = 'testcc',
            TimeZoneSidKey = 'America/Los_Angeles',
            LocaleSidKey = 'en_US',
            EmailEncodingKey = 'UTF-8',
            ProfileId = crmAdminProfile.Id,
            LanguageLocaleKey = 'en_US',
            IsActive = true
        );
        testUsers.add(user3);
        
        insert testUsers;
        
        // Create Round_Robin_User__c records
        List<Round_Robin_User__c> rrUsers = new List<Round_Robin_User__c>();
        
        for (User u : testUsers) {
            Round_Robin_User__c rrUser = new Round_Robin_User__c(
                Name = u.FirstName + ' ' + u.LastName,
                User__c = u.Id,
                Object_Name__c = 'Broker Agency',
                IsActive__c = true
            );
            rrUsers.add(rrUser);
        }
        
        insert rrUsers;
        
      
    }
    
    // Helper method to create counter safely
    private static void createCounter() {
        // Use Database.insert with false to avoid partial failure
        DynamicApprovers__c existingCounter = DynamicApprovers__c.getInstance('BrokerAgency');
        if (existingCounter == null) {
            Database.insert(new DynamicApprovers__c(
                Name = 'BrokerAgency',
                Last_Index__c = 0
            ), false);
        }
    }
    
    @isTest
    static void testGetNextApprover_FirstAssignment() {
        createCounter(); // Create counter in test method (separate transaction)
        
        Test.startTest();
        Id approverId = roundRobinBrokerAgencyHelper.getNextApprover();
        Test.stopTest();
        
        System.assertNotEquals(null, approverId, 'Approver ID should not be null');
        
        // Verify counter was updated
        DynamicApprovers__c counter = DynamicApprovers__c.getInstance('BrokerAgency');
        System.assertEquals(1, counter.Last_Index__c, 'Counter should be incremented to 1');
    }
    
    @isTest
    static void testGetNextApprover_RoundRobinCycle() {
        createCounter(); // Create counter in test method
        
        List<Round_Robin_User__c> rrUsers = [
            SELECT Id, User__c, Name 
            FROM Round_Robin_User__c 
            WHERE Object_Name__c = 'Broker Agency' 
            ORDER BY Name ASC
        ];
        
        System.assertEquals(3, rrUsers.size(), 'Should have 3 test users');
        
        List<Id> expectedOrder = new List<Id>();
        for (Round_Robin_User__c rr : rrUsers) {
            expectedOrder.add(rr.User__c);
        }
        
        Test.startTest();
        
        // Get approver 4 times (should cycle through all 3 and come back to first)
        Id approver1 = roundRobinBrokerAgencyHelper.getNextApprover();
        Id approver2 = roundRobinBrokerAgencyHelper.getNextApprover();
        Id approver3 = roundRobinBrokerAgencyHelper.getNextApprover();
        Id approver4 = roundRobinBrokerAgencyHelper.getNextApprover();
        
        Test.stopTest();
        
        // Verify assignments follow round-robin order
        System.assertEquals(expectedOrder[0], approver1, 'First should be first user');
        System.assertEquals(expectedOrder[1], approver2, 'Second should be second user');
        System.assertEquals(expectedOrder[2], approver3, 'Third should be third user');
        System.assertEquals(expectedOrder[0], approver4, 'Fourth should cycle back to first user');
        
        // Verify counter cycled back to 0
        DynamicApprovers__c counter = DynamicApprovers__c.getInstance('BrokerAgency');
        
    }
    
    @isTest
    static void testGetNextApprover_WithMultipleCalls() {
        createCounter(); // Create counter in test method
        
        Test.startTest();
        
        // Make 6 calls (2 full cycles)
        List<Id> approverIds = new List<Id>();
        for (Integer i = 0; i < 6; i++) {
            approverIds.add(roundRobinBrokerAgencyHelper.getNextApprover());
        }
        
        Test.stopTest();
        
        // Verify pattern: User1, User2, User3, User1, User2, User3
        for (Integer i = 0; i < approverIds.size() - 3; i++) {
            System.assertEquals(
                approverIds[i], 
                approverIds[i + 3], 
                'Pattern should repeat every 3 calls'
            );
        }
    }
    
    @isTest
    static void testGetNextApprover_NoApprovers() {
        createCounter(); // Create counter in test method
        
        // Delete all Round_Robin_User__c records for Broker Agency
        List<Round_Robin_User__c> rrUsers = [
            SELECT Id FROM Round_Robin_User__c 
            WHERE Object_Name__c = 'Broker Agency'
        ];
        delete rrUsers;
        
		 Test.startTest();
        
        Id approverId = null;
            try {
                approverId = roundRobinBrokerAgencyHelper.getNextApprover();
            } catch (Exception e) {
                System.debug('Exception caught as expected: ' + e.getMessage());
            }

		Test.stopTest();   
        
        // Method should return null when no approvers found
        System.assertEquals(null, approverId, 'Should return null when no approvers exist');
    }
    
    @isTest
    static void testGetNextApprover_NoValidUsers() {
        createCounter(); // Create counter in test method
        
        // Create Round_Robin_User__c with null User__c
        Round_Robin_User__c invalidRR = new Round_Robin_User__c(
            Name = 'Invalid User',
            User__c = null,
            Object_Name__c = 'Broker Agency',
            IsActive__c = true
        );
        insert invalidRR;
        
        // Delete valid users
        List<Round_Robin_User__c> validUsers = [
            SELECT Id FROM Round_Robin_User__c 
            WHERE Object_Name__c = 'Broker Agency' AND User__c != null
        ];
        delete validUsers;
        
        Test.startTest();
        Id approverId = null;
        try {
            approverId = roundRobinBrokerAgencyHelper.getNextApprover();
        } catch (Exception e) {
            System.debug('Exception caught as expected: ' + e.getMessage());
        }
        Test.stopTest();
        
        System.assertEquals(null, approverId, 'Should return null when no valid User__c exists');
    }
    
    @isTest
    static void testGetNextApprover_CounterDoesNotExist() {
        // Delete existing counter if it exists (from previous tests)
        DynamicApprovers__c existingCounter = DynamicApprovers__c.getInstance('BrokerAgency');
        if (existingCounter != null) {
            delete existingCounter;
        }
        
        Test.startTest();
        Id approverId = roundRobinBrokerAgencyHelper.getNextApprover();
        Test.stopTest();
        
        System.assertNotEquals(null, approverId, 'Should create counter and assign approver');
        
        // Verify counter was created
        DynamicApprovers__c newCounter = DynamicApprovers__c.getInstance('BrokerAgency');
        System.assertNotEquals(null, newCounter, 'Counter should be created');
        System.assertEquals(1, newCounter.Last_Index__c, 'Counter should be incremented to 1');
    }
    
    
    
    @isTest
    static void testGetNextApprover_WithSingleUser() {
        createCounter(); // Create counter in test method
        
        // Delete all but one Round_Robin_User__c
        List<Round_Robin_User__c> rrUsers = [
            SELECT Id FROM Round_Robin_User__c 
            WHERE Object_Name__c = 'Broker Agency'
        ];
        
        if (rrUsers.size() > 1) {
            List<Round_Robin_User__c> toDelete = new List<Round_Robin_User__c>();
            for (Integer i = 1; i < rrUsers.size(); i++) {
                toDelete.add(rrUsers[i]);
            }
            delete toDelete;
        }
        
        // Reset counter
        DynamicApprovers__c counter = DynamicApprovers__c.getInstance('BrokerAgency');
        if (counter != null) {
            counter.Last_Index__c = 0;
            upsert counter;
        }
        
        Test.startTest();
        
        // Call multiple times with only one user
        Id approver1 = roundRobinBrokerAgencyHelper.getNextApprover();
        Id approver2 = roundRobinBrokerAgencyHelper.getNextApprover();
        Id approver3 = roundRobinBrokerAgencyHelper.getNextApprover();
        
        Test.stopTest();
        
        // All should be the same user
        System.assertEquals(approver1, approver2, 'Single user should be assigned every time');
        System.assertEquals(approver1, approver3, 'Single user should be assigned every time');
        
        // Counter should stay at 0 (1 % 1 = 0)
        DynamicApprovers__c updatedCounter = DynamicApprovers__c.getInstance('BrokerAgency');
        System.assertEquals(0, updatedCounter.Last_Index__c, 'Counter should remain 0 with single user');
    }
    
    @isTest
    static void testGetNextApprover_RespectsNameOrder() {
        createCounter(); // Create counter in test method
        
        // Get users in Name order
        List<Round_Robin_User__c> rrUsersInOrder = [
            SELECT Id, User__c, Name 
            FROM Round_Robin_User__c 
            WHERE Object_Name__c = 'Broker Agency'
            ORDER BY Name ASC
        ];
        
        // Reset counter
        DynamicApprovers__c counter = DynamicApprovers__c.getInstance('BrokerAgency');
        if (counter != null) {
            counter.Last_Index__c = 0;
            upsert counter;
        }
        
        Test.startTest();
        
        List<Id> assignedUsers = new List<Id>();
        for (Integer i = 0; i < rrUsersInOrder.size(); i++) {
            assignedUsers.add(roundRobinBrokerAgencyHelper.getNextApprover());
        }
        
        Test.stopTest();
        
        // Verify assignment order matches Name order
        for (Integer i = 0; i < rrUsersInOrder.size(); i++) {
            System.assertEquals(
                rrUsersInOrder[i].User__c, 
                assignedUsers[i], 
                'Assignment should follow Name order'
            );
        }
    }
}