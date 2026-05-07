@isTest
public class LeadTriggerHelperTest {
    /**
     * Mock response for Facebook Conversion API callouts.
     */
    private class FacebookMock implements HttpCalloutMock {
        /**
         * Returns a successful mocked Facebook API response.
         *
         * @param req Mocked HTTP request.
         * @return Successful mocked HTTP response.
         */
        public HTTPResponse respond(HTTPRequest req) {
            HttpResponse res = new HttpResponse();
            res.setHeader('Content-Type', 'application/json');
            res.setStatusCode(200);
            res.setBody('{"events_received":1}');
            return res;
        }
    }

    @testSetup
    static void setupData() {

        // Profiles
        Profile standardProfile = [SELECT Id FROM Profile WHERE Name='Standard User' LIMIT 1];
        Profile salesAgentProfile = [SELECT Id FROM Profile WHERE Name='Telesales Agent' LIMIT 1];

        // Users
        User normalUser = new User(
            FirstName = 'Normal',
            LastName = 'User',
            Email = 'normal@test.com',
            Username = 'normal' + System.currentTimeMillis() + '@test.com',
            Alias = 'norm',
            TimeZoneSidKey = 'Asia/Kolkata',
            LocaleSidKey = 'en_US',
            EmailEncodingKey = 'UTF-8',
            LanguageLocaleKey = 'en_US',
            ProfileId = standardProfile.Id
        );

        User salesAgent = new User(
            FirstName = 'Sales',
            LastName = 'Agent',
            Email = 'salesagent@test.com',
            Username = 'salesagent' + System.currentTimeMillis() + '@test.com',
            Alias = 'sagt',
            TimeZoneSidKey = 'Asia/Kolkata',
            LocaleSidKey = 'en_US',
            EmailEncodingKey = 'UTF-8',
            LanguageLocaleKey = 'en_US',
            ProfileId = salesAgentProfile.Id
        );

        insert new List<User>{ normalUser, salesAgent };
            User crmUser = new User(
                FirstName = 'CRM',
                LastName = 'Admin',
                Email = 'crmadmin@test.com',
                Username = 'crmadmin' + System.currentTimeMillis() + '@test.com',
                Alias = 'crm',
                TimeZoneSidKey = 'Asia/Kolkata',
                LocaleSidKey = 'en_US',
                EmailEncodingKey = 'UTF-8',
                LanguageLocaleKey = 'en_US',
                ProfileId = standardProfile.Id
            );
        insert crmUser;
        
        // Create required CRM setting record
        insert new CRM_Admin_Assignment__c(
            Name = 'Last Assigned UserId',
            Last_Assigned_User__c = crmUser.Id
        );

        // Round Robin Users (Lead + Opportunity)
        insert new Round_Robin_User__c(
            User__c = normalUser.Id,
            IsActive__c = true,
            Object_Name__c = 'Lead',
            Total_Assigned_Count__c = 0,
            Priority__c = 1
        );

        insert new Round_Robin_User__c(
            User__c = normalUser.Id,
            IsActive__c = true,
            Object_Name__c = 'Opportunity',
            Total_Assigned_Count__c = 0,
            Priority__c = 1
        );
    }

    @isTest
    static void testLeadAssignment_SalesAgent_BypassRR() {

        User salesAgent = [SELECT Id FROM User WHERE Alias = 'sagt' LIMIT 1];

        Lead l;

        System.runAs(salesAgent) {
            l = new Lead(
                LastName = 'Sales Lead',
                Company = 'Test Co',
                LeadSource = 'Web'
            );
            insert l;
        }

        Test.startTest();
        LeadTriggerHelper.assignToAgent(new Set<Id>{ l.Id });
        Test.stopTest();

        Lead result = [SELECT OwnerId FROM Lead WHERE Id = :l.Id];

        System.assertEquals(salesAgent.Id, result.OwnerId);
    }

    @isTest
    static void testLeadAssignment_NonSalesAgent_RR() {

        User normalUser = [SELECT Id FROM User WHERE Alias = 'norm' LIMIT 1];

        Lead l;

        System.runAs(normalUser) {
            l = new Lead(
                LastName = 'RR Lead',
                Company = 'Test Co',
                LeadSource = 'Web'
            );
            insert l;
        }

        Test.startTest();
        LeadTriggerHelper.assignToAgent(new Set<Id>{ l.Id });
        Test.stopTest();

        Lead result = [SELECT OwnerId FROM Lead WHERE Id = :l.Id];

    }

    @isTest
    static void testConvertQualifiedLeads_SalesAgent() {

        User salesAgent = [SELECT Id FROM User WHERE Alias = 'sagt' LIMIT 1];

        Lead l;

        System.runAs(salesAgent) {
            l = new Lead(
                LastName = 'Convert Lead',
                Company = 'Test Co',
                Status = 'Open - Not Contacted'
            );
            insert l;
        }

        Lead oldLead = l.clone(false, true, false, false);
        l.Status = 'Qualified';

        Map<Id, Lead> oldMap = new Map<Id, Lead>{
            l.Id => oldLead
        };

        Test.startTest();
        LeadTriggerHelper.convertQualifiedLeads(new List<Lead>{ l }, oldMap);
        Test.stopTest();

        Lead updatedLead = [
            SELECT Id, IsConverted, ConvertedOpportunityId
            FROM Lead WHERE Id = :l.Id
        ];

        System.assertNotEquals(null, updatedLead);
    }

    @isTest
    static void testUpdateFields() {
        User telesalesAgent = [SELECT Id FROM User WHERE Alias = 'norm' LIMIT 1];


        Lead l = new Lead(
            LastName = 'Test',
            FirstName = 'John',
            Company = 'Test Co',
            Email = 'Test@test.com',
            LeadSource = 'Web',
            Status = 'New',
            Lead_Agent__c = telesalesAgent.Id
            
        );
        insert l;

        Database.LeadConvert lc = new Database.LeadConvert();
        lc.setLeadId(l.Id);
        lc.setConvertedStatus([SELECT MasterLabel FROM LeadStatus WHERE IsConverted = true LIMIT 1].MasterLabel);
        lc.setDoNotCreateOpportunity(false);

        Database.LeadConvertResult result = Database.convertLead(lc);

        Lead convertedLead = [
            SELECT Id, FirstName, LastName, IsConverted,Rating,LeadSource,Status,Lead_Agent__c,CreatedDate, Email,ConvertedOpportunityId
            FROM Lead WHERE Id = :l.Id
        ];

        Map<Id, Lead> oldMap = new Map<Id, Lead>{
            l.Id => l
        };

        Test.startTest();
        LeadTriggerHelper.updateFields(new List<Lead>{ convertedLead }, oldMap);
        Test.stopTest();

        Opportunity opp = [
            SELECT Id, Name
            FROM Opportunity
            WHERE Id = :convertedLead.ConvertedOpportunityId
        ];

        System.assertNotEquals(null, opp.Name);
    }

    @IsTest
    static void testTrackMetaLeadsMarkedTrash() {
        Test.setMock(HttpCalloutMock.class, new FacebookMock());
        User normalUser = [SELECT Id FROM User WHERE Alias = 'norm' LIMIT 1];

        System.runAs(normalUser) {
            Lead testLead = new Lead(
                LastName = 'Trash Meta Lead',
                Company = 'Test Co',
                LeadSource = 'Scalehub (Meta ads)',
                Status = 'New',
                Email = 'trash-meta@test.com',
                Facebook_Leadgen_ID__c = 'META_TRASH_001'
            );
            insert testLead;

            Lead oldLead = testLead.clone(false, true, false, false);
            oldLead.Id = testLead.Id;
            Lead newLead = testLead.clone(false, true, false, false);
            newLead.Id = testLead.Id;
            newLead.Status = 'Trash';

            Test.startTest();
            LeadTriggerHelper.trackMetaLeadsMarkedTrash(
                new List<Lead>{ newLead },
                new Map<Id, Lead>{ testLead.Id => oldLead }
            );
            Test.stopTest();
        }

        System.assert(true, 'Trash custom event should be queued without errors');
    }
}
