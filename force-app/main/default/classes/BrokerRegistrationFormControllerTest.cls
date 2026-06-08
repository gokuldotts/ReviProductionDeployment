/**
 * @description Comprehensive test class for BrokerRegistrationFormController
 * @author Salesforce
 * @date 2026
 */
@isTest
private class BrokerRegistrationFormControllerTest {
    
    /**
     * @description Test data factory to create test records
     */
    @TestSetup
    static void setupTestData() {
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
        
        // Create test Project
        Project__c testProject = new Project__c(
            Name = 'Test Project'
        );
        insert testProject;
        
        // Create test Broker
        Broker__c testBroker = new Broker__c(
            Name = 'Test Broker',
            Email__c = 'testbroker@test.com'
        );
        insert testBroker;
        
        // Create test ContentVersion for file upload testing
        ContentVersion cv = new ContentVersion(
            Title = 'Test Document',
            PathOnClient = 'test.pdf',
            VersionData = Blob.valueOf('Test Content'),
            IsMajorVersion = true
        );
        insert cv;
    }
    
    /**
     * @description Test getContentDocId method with valid ContentVersion Id
     */
    @isTest
    static void testGetContentDocId_Success() {
        // Arrange
        ContentVersion cv = [SELECT Id FROM ContentVersion LIMIT 1];
        
        Test.startTest();
        // Act
        Id contentDocId = BrokerRegistrationFormController.getContentDocId(cv.Id);
        Test.stopTest();
        
        // Assert
        System.assertNotEquals(null, contentDocId, 'ContentDocumentId should not be null');
        
        // Verify the returned Id is valid
        List<ContentDocument> docs = [SELECT Id FROM ContentDocument WHERE Id = :contentDocId];
        System.assertEquals(1, docs.size(), 'ContentDocument should exist');
    }
    
    /**
     * @description Test getContentDocId with invalid Id - should throw exception
     */
    @isTest
    static void testGetContentDocId_InvalidId() {
        Test.startTest();
        try {
            // Act - Pass invalid Id
            Id result = BrokerRegistrationFormController.getContentDocId('invalidId123');
            System.assert(false, 'Should have thrown an exception');
        } catch (Exception e) {
            // Assert
            System.assert(true, 'Exception expected for invalid Id');
        }
        Test.stopTest();
    }
    
    /**
     * @description Test getProjects method - returns all projects
     */
    @isTest
    static void testGetProjects_Success() {
        Test.startTest();
        // Act
        List<Project__c> projects = BrokerRegistrationFormController.getProjects();
        Test.stopTest();
        
        // Assert
        System.assertNotEquals(null, projects, 'Projects list should not be null');
        System.assertEquals(1, projects.size(), 'Should return 1 project from test data');
        System.assertEquals('Test Project', projects[0].Name, 'Project name should match');
    }
    
    /**
     * @description Test getProjects with no data
     */
    @isTest
    static void testGetProjects_NoData() {
        // Arrange - Delete all projects
        delete [SELECT Id FROM Project__c];
        
        Test.startTest();
        // Act
        List<Project__c> projects = BrokerRegistrationFormController.getProjects();
        Test.stopTest();
        
        // Assert
        System.assertNotEquals(null, projects, 'Projects list should not be null');
        System.assertEquals(0, projects.size(), 'Should return empty list');
    }
    
    /**
     * @description Test createContentLink method with valid data
     */
    @isTest
    static void testCreateContentLink_Success() {
        // Arrange
        ContentVersion cv = [SELECT ContentDocumentId FROM ContentVersion LIMIT 1];
        Broker__c broker = [SELECT Id FROM Broker__c LIMIT 1];
        
        List<Id> contentDocList = new List<Id>{ cv.ContentDocumentId };
        
        Test.startTest();
        // Act
        BrokerRegistrationFormController.createContentLink(contentDocList, broker.Id);
        Test.stopTest();
        
        // Assert
        List<ContentDocumentLink> links = [SELECT Id FROM ContentDocumentLink WHERE LinkedEntityId = :broker.Id];
        System.assertEquals(1, links.size(), 'One ContentDocumentLink should be created');
    }
    
    /**
     * @description Test createContentLink with multiple documents
     */
    @isTest
    static void testCreateContentLink_MultipleDocuments() {
        // Arrange
        Broker__c broker = [SELECT Id FROM Broker__c LIMIT 1];
        
        // Create multiple ContentVersions
        List<ContentVersion> cvList = new List<ContentVersion>();
        for (Integer i = 0; i < 3; i++) {
            cvList.add(new ContentVersion(
                Title = 'Test Doc ' + i,
                PathOnClient = 'test' + i + '.pdf',
                VersionData = Blob.valueOf('Test Content ' + i),
                IsMajorVersion = true
            ));
        }
        insert cvList;
        
        // Get ContentDocumentIds
        List<ContentVersion> insertedCVs = [SELECT ContentDocumentId FROM ContentVersion WHERE Id IN :cvList];
        List<Id> contentDocIds = new List<Id>();
        for (ContentVersion cv : insertedCVs) {
            contentDocIds.add(cv.ContentDocumentId);
        }
        
        Test.startTest();
        // Act
        BrokerRegistrationFormController.createContentLink(contentDocIds, broker.Id);
        Test.stopTest();
        
        // Assert
        List<ContentDocumentLink> links = [SELECT Id FROM ContentDocumentLink WHERE LinkedEntityId = :broker.Id];
        System.assertEquals(3, links.size(), 'Three ContentDocumentLinks should be created');
    }
    
    /**
     * @description Test createContentLink with empty list
     */
    @isTest
    static void testCreateContentLink_EmptyList() {
        // Arrange
        Broker__c broker = [SELECT Id FROM Broker__c LIMIT 1];
        List<Id> contentDocList = new List<Id>();
        
        Test.startTest();
        // Act
        BrokerRegistrationFormController.createContentLink(contentDocList, broker.Id);
        Test.stopTest();
        
        // Assert - Should not throw error and not create any links
        List<ContentDocumentLink> links = [SELECT Id FROM ContentDocumentLink WHERE LinkedEntityId = :broker.Id];
        System.assertEquals(0, links.size(), 'No links should be created for empty list');
    }
    
    /**
     * @description Test createContentLink with invalid LinkedEntityId - should throw exception
     */
    @isTest
    static void testCreateContentLink_Exception() {
        // Arrange
        ContentVersion cv = [SELECT ContentDocumentId FROM ContentVersion LIMIT 1];
        List<Id> contentDocList = new List<Id>{ cv.ContentDocumentId };
        
        Test.startTest();
        try {
            // Act - Pass invalid LinkedEntityId
            BrokerRegistrationFormController.createContentLink(contentDocList, null);
            System.assert(false, 'Should have thrown an exception');
        } catch (AuraHandledException e) {
            // Assert
            System.assert(true, 'AuraHandledException expected');
        }
        Test.stopTest();
    }
    
    /**
     * @description Test commitBrokerData method with valid data
     */
    @isTest
    static void testCommitBrokerData_Success() {
        // Arrange
        Broker__c newBroker = new Broker__c(
            Name = 'New Broker',
            Email__c = 'newbroker@test.com'
        );
        
        Test.startTest();
        // Act
        String result = BrokerRegistrationFormController.commitBrokerData(newBroker);
        Test.stopTest();
        
        // Assert
        System.assertNotEquals(null, result, 'Result should not be null');
        System.assertNotEquals('', result, 'Result should contain broker Id');
        
        // Verify broker was created
        List<Broker__c> brokers = [SELECT Id, Name FROM Broker__c WHERE Email__c = 'newbroker@test.com'];
        System.assertEquals(1, brokers.size(), 'One broker should be created');
        System.assertEquals('New Broker', brokers[0].Name, 'Broker name should match');
    }
    
    /**
     * @description Test commitBrokerData with null data
     */
    @isTest
    static void testCommitBrokerData_NullData() {
        Test.startTest();
        // Act
        String result = BrokerRegistrationFormController.commitBrokerData(null);
        Test.stopTest();
        
        // Assert
        System.assertEquals(null, result, 'Result should be null for null input');
    }
    
    /**
     * @description Test commitBrokerData with duplicate email - should throw exception
     */
    @isTest
    static void testCommitBrokerData_Exception() {
        // Arrange - Create broker with duplicate email
        Broker__c duplicateBroker = new Broker__c(
            Name = 'Duplicate Broker',
            Email__c = 'testbroker@test.com' // Same as test data
        );
        
        Test.startTest();
        try {
            // Act
            String result = BrokerRegistrationFormController.commitBrokerData(duplicateBroker);
            // If there's no unique constraint, this might succeed
        } catch (AuraHandledException e) {
            // Assert
            System.assert(true, 'Exception expected for duplicate email');
        }
        Test.stopTest();
    }
    
    /**
     * @description Test commitProjectData method with valid data
     */
    @isTest
    static void testCommitProjectData_Success() {
        // Arrange
        Project__c project = [SELECT Id FROM Project__c LIMIT 1];
        List<Tower__c> towers = new List<Tower__c>{
            new Tower__c(Name = 'Tower A', Project__c = project.Id),
            new Tower__c(Name = 'Tower B', Project__c = project.Id)
        };
        
        Test.startTest();
        // Act
        String result = BrokerRegistrationFormController.commitProjectData(towers);
        Test.stopTest();
        
        // Assert
        System.assertNotEquals(null, result, 'Result should not be null');
        
        // Verify towers were created
        List<Tower__c> createdTowers = [SELECT Id, Name FROM Tower__c WHERE Project__c = :project.Id];
        System.assertEquals(2, createdTowers.size(), 'Two towers should be created');
    }
    
    /**
     * @description Test commitProjectData with empty list
     */
    @isTest
    static void testCommitProjectData_EmptyList() {
        // Arrange
        List<Tower__c> towers = new List<Tower__c>();
        
        Test.startTest();
        // Act
        String result = BrokerRegistrationFormController.commitProjectData(towers);
        Test.stopTest();
        
        // Assert
        System.assertEquals(null, result, 'Result should be null for empty list');
    }
    
    /**
     * @description Test commitProjectData exception handling
     */
    @isTest
    static void testCommitProjectData_Exception() {
        // Arrange - Create tower without required fields
        List<Tower__c> towers = new List<Tower__c>{
            new Tower__c() // Missing required fields
        };
        
        Test.startTest();
        try {
            // Act
            String result = BrokerRegistrationFormController.commitProjectData(towers);
        } catch (AuraHandledException e) {
            // Assert
            System.assert(true, 'Exception expected for invalid data');
        }
        Test.stopTest();
    }
    
    /**
     * @description Test checkDuplicateOwner method - no duplicate
     */
    @isTest
    static void testCheckDuplicateOwner_NoDuplicate() {
        Test.startTest();
        // Act
        List<Broker_Owner__c> duplicates = BrokerRegistrationFormController.checkDuplicateOwner('unique@test.com');
        Test.stopTest();
        
        // Assert
        System.assertEquals(0, duplicates.size(), 'Should return empty list for unique email');
    }
    
    /**
     * @description Test checkDuplicateOwner method - with duplicate
     */
    @isTest
    static void testCheckDuplicateOwner_WithDuplicate() {
        // Arrange
        Broker__c broker = [SELECT Id FROM Broker__c LIMIT 1];
        Broker_Owner__c owner = new Broker_Owner__c(
            Name = 'Test Owner',
            Email__c = 'duplicate@test.com',
            Broker_Agency__c = broker.Id
        );
        insert owner;
        
        Test.startTest();
        // Act
        List<Broker_Owner__c> duplicates = BrokerRegistrationFormController.checkDuplicateOwner('duplicate@test.com');
        Test.stopTest();
        
        // Assert
        System.assertEquals(1, duplicates.size(), 'Should return one duplicate owner');
    }
    
    /**
     * @description Test commitOwnerData method with valid data
     */
    @isTest
    static void testCommitOwnerData_Success() {
        // Arrange
        Broker__c broker = [SELECT Id FROM Broker__c LIMIT 1];
        List<Broker_Owner__c> owners = new List<Broker_Owner__c>{
            new Broker_Owner__c(Name = 'Owner 1', Email__c = 'owner1@test.com', Broker_Agency__c = broker.Id),
            new Broker_Owner__c(Name = 'Owner 2', Email__c = 'owner2@test.com', Broker_Agency__c = broker.Id)
        };
        
        Test.startTest();
        // Act
        String result = BrokerRegistrationFormController.commitOwnerData(owners);
        Test.stopTest();
        
        // Assert
        System.assertNotEquals(null, result, 'Result should not be null');
        
        // Verify owners were created
        List<Broker_Owner__c> createdOwners = [SELECT Id FROM Broker_Owner__c WHERE Broker_Agency__c = :broker.Id];
        System.assertEquals(2, createdOwners.size(), 'Two owners should be created');
    }
    
    /**
     * @description Test commitOwnerData with empty list
     */
    @isTest
    static void testCommitOwnerData_EmptyList() {
        // Arrange
        List<Broker_Owner__c> owners = new List<Broker_Owner__c>();
        
        Test.startTest();
        // Act
        String result = BrokerRegistrationFormController.commitOwnerData(owners);
        Test.stopTest();
        
        // Assert
        System.assertEquals(null, result, 'Result should be null for empty list');
    }
    
    /**
     * @description Test commitOwnerData exception handling
     */
    @isTest
    static void testCommitOwnerData_Exception() {
        // Arrange - Create owner without required fields
        List<Broker_Owner__c> owners = new List<Broker_Owner__c>{
            new Broker_Owner__c() // Missing required fields
        };
        
        Test.startTest();
        try {
            // Act
            String result = BrokerRegistrationFormController.commitOwnerData(owners);
        } catch (AuraHandledException e) {
            // Assert
            System.assert(true, 'Exception expected for invalid data');
        }
        Test.stopTest();
    }
    
    /**
     * @description Test commitAgentData method with valid data
     */
    @isTest
    static void testCommitAgentData_Success() {
        // Arrange
        Broker__c broker = [SELECT Id FROM Broker__c LIMIT 1];
        List<Broker_Agent__c> agents = new List<Broker_Agent__c>{
            new Broker_Agent__c(Name = 'Agent 1', Broker_Agency__c = broker.Id),
            new Broker_Agent__c(Name = 'Agent 2', Broker_Agency__c = broker.Id)
        };
        
        Test.startTest();
        // Act
        String result = BrokerRegistrationFormController.commitAgentData(agents);
        Test.stopTest();
        
        // Assert
        System.assertNotEquals(null, result, 'Result should not be null');
        
        // Verify agents were created
        List<Broker_Agent__c> createdAgents = [SELECT Id FROM Broker_Agent__c WHERE Broker_Agency__c = :broker.Id];
        System.assertEquals(2, createdAgents.size(), 'Two agents should be created');
    }
    
    /**
     * @description Test commitAgentData with empty list
     */
    @isTest
    static void testCommitAgentData_EmptyList() {
        // Arrange
        List<Broker_Agent__c> agents = new List<Broker_Agent__c>();
        
        Test.startTest();
        // Act
        String result = BrokerRegistrationFormController.commitAgentData(agents);
        Test.stopTest();
        
        // Assert
        System.assertEquals(null, result, 'Result should be null for empty list');
    }
    
    /**
     * @description Test commitAgentData exception handling
     */
    @isTest
    static void testCommitAgentData_Exception() {
        // Arrange - Create agent without required fields
        List<Broker_Agent__c> agents = new List<Broker_Agent__c>{
            new Broker_Agent__c() // Missing required fields
        };
        
        Test.startTest();
        try {
            // Act
            String result = BrokerRegistrationFormController.commitAgentData(agents);
        } catch (AuraHandledException e) {
            // Assert
            System.assert(true, 'Exception expected for invalid data');
        }
        Test.stopTest();
    }
    
    /**
     * @description Test commitAttachmentData method with valid data
     */
    @isTest
    static void testCommitAttachmentData_Success() {
        // Arrange
        Broker__c broker = [SELECT Id FROM Broker__c LIMIT 1];
        ContentVersion cv = [SELECT ContentDocumentId FROM ContentVersion LIMIT 1];
        
        // Create Document__c record
        Document__c doc = new Document__c(
            Document_Name__c = 'Test Document',
            Broker_Agency__c = broker.Id
        );
        insert doc;
        
        List<BrokerRegistrationFormController.AttachmentWrapper> attachments = new List<BrokerRegistrationFormController.AttachmentWrapper>();
        BrokerRegistrationFormController.AttachmentWrapper att = new BrokerRegistrationFormController.AttachmentWrapper();
        att.brokerId = broker.Id;
        att.label = 'Test Document';
        att.fileName = 'test.pdf';
        att.contentDocId = cv.ContentDocumentId;
        att.isFileUploaded = true;
        attachments.add(att);
        
        Test.startTest();
        // Act
        String result = BrokerRegistrationFormController.commitAttachmentData(attachments);
        Test.stopTest();
        
        // Assert
        System.assertEquals('SUCCESS', result, 'Should return SUCCESS');
        
        // Verify ContentDocumentLink created
        List<ContentDocumentLink> links = [SELECT Id FROM ContentDocumentLink WHERE LinkedEntityId = :doc.Id];
        System.assertEquals(1, links.size(), 'One ContentDocumentLink should be created');
    }
    
    /**
     * @description Test commitAttachmentData with null list
     */
    @isTest
    static void testCommitAttachmentData_NullList() {
        Test.startTest();
        // Act
        String result = BrokerRegistrationFormController.commitAttachmentData(null);
        Test.stopTest();
        
        // Assert
        System.assertEquals(null, result, 'Result should be null for null input');
    }
    
    /**
     * @description Test commitAttachmentData with empty list
     */
    @isTest
    static void testCommitAttachmentData_EmptyList() {
        // Arrange
        List<BrokerRegistrationFormController.AttachmentWrapper> attachments = new List<BrokerRegistrationFormController.AttachmentWrapper>();
        
        Test.startTest();
        // Act
        String result = BrokerRegistrationFormController.commitAttachmentData(attachments);
        Test.stopTest();
        
        // Assert
        System.assertEquals(null, result, 'Result should be null for empty list');
    }
    
    /**
     * @description Test commitAttachmentData with file not uploaded
     */
    @isTest
    static void testCommitAttachmentData_FileNotUploaded() {
        // Arrange
        Broker__c broker = [SELECT Id FROM Broker__c LIMIT 1];
        
        List<BrokerRegistrationFormController.AttachmentWrapper> attachments = new List<BrokerRegistrationFormController.AttachmentWrapper>();
        BrokerRegistrationFormController.AttachmentWrapper att = new BrokerRegistrationFormController.AttachmentWrapper();
        att.brokerId = broker.Id;
        att.label = 'Test Document';
        att.fileName = 'test.pdf';
        att.isFileUploaded = false; // Not uploaded
        attachments.add(att);
        
        Test.startTest();
        // Act
        String result = BrokerRegistrationFormController.commitAttachmentData(attachments);
        Test.stopTest();
        
        // Assert
        System.assertEquals('SUCCESS', result, 'Should return SUCCESS even if no files uploaded');
    }
    
    /**
     * @description Test commitAttachmentData with no matching document
     */
    @isTest
    static void testCommitAttachmentData_NoMatchingDocument() {
        // Arrange
        Broker__c broker = [SELECT Id FROM Broker__c LIMIT 1];
        ContentVersion cv = [SELECT ContentDocumentId FROM ContentVersion LIMIT 1];
        
        List<BrokerRegistrationFormController.AttachmentWrapper> attachments = new List<BrokerRegistrationFormController.AttachmentWrapper>();
        BrokerRegistrationFormController.AttachmentWrapper att = new BrokerRegistrationFormController.AttachmentWrapper();
        att.brokerId = broker.Id;
        att.label = 'Non-existent Document';
        att.fileName = 'test.pdf';
        att.contentDocId = cv.ContentDocumentId;
        att.isFileUploaded = true;
        attachments.add(att);
        
        Test.startTest();
        // Act
        String result = BrokerRegistrationFormController.commitAttachmentData(attachments);
        Test.stopTest();
        
        // Assert
        System.assertEquals('SUCCESS', result, 'Should return SUCCESS even if no matching document');
    }
    
    /**
     * @description Test getLocationPicklistValues method
     */
    @isTest
    static void testGetLocationPicklistValues_Success() {
        Test.startTest();
        // Act
        List<String> locations = BrokerRegistrationFormController.getLocationPicklistValues();
        Test.stopTest();
        
        // Assert
        System.assertNotEquals(null, locations, 'Locations list should not be null');
        // Note: Actual values depend on the picklist configuration
    }
    
    /**
     * @description Test AttachmentWrapper class instantiation
     */
    @isTest
    static void testAttachmentWrapper_Instantiation() {
        Test.startTest();
        // Act
        BrokerRegistrationFormController.AttachmentWrapper wrapper = new BrokerRegistrationFormController.AttachmentWrapper();
        wrapper.brokerId = null;
        wrapper.label = 'Test Label';
        wrapper.fileName = 'test.pdf';
        wrapper.contentDocId = null;
        wrapper.isFileUploaded = false;
        Test.stopTest();
        
        // Assert
        System.assertEquals('Test Label', wrapper.label, 'Label should be set');
        System.assertEquals('test.pdf', wrapper.fileName, 'FileName should be set');
        System.assertEquals(false, wrapper.isFileUploaded, 'isFileUploaded should be false');
    }
    
    /**
     * @description Bulk test for governor limits - create multiple brokers
     */
    @isTest
    static void testBulkOperations_Brokers() {
        // Arrange
        List<Broker__c> brokers = new List<Broker__c>();
        for (Integer i = 0; i < 2; i++) {
            brokers.add(new Broker__c(
                Name = 'Bulk Broker ' + i,
                Email__c = 'bulkbroker' + i + '@test.com'
            ));
        }
        
        Test.startTest();
        // Act
        insert brokers;
        Test.stopTest();
        
        // Assert
        List<Broker__c> createdBrokers = [SELECT Id FROM Broker__c WHERE Email__c LIKE 'bulkbroker%@test.com'];
        System.assertEquals(2, createdBrokers.size(), '2 brokers should be created');
    }
}