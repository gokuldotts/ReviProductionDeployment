@isTest
public class OpportunityCloneControllerTest {

    @testSetup
    static void setupData() {

        // -------- Account --------
        Account acc = new Account(Name = 'Test Account');
        insert acc;

        // -------- Product (Unit) --------
        Product2 unit = new Product2(
            Name = 'Test Unit',
            IsActive = true,
            Unit_Status__c = 'Reserved'
        );
        insert unit;

        // -------- User --------
        Profile p = [
            SELECT Id FROM Profile WHERE Name = 'Standard User' LIMIT 1
        ];

        User u = new User(
            Alias = 'testu',
            Email = 'testu@test.com',
            EmailEncodingKey = 'UTF-8',
            LastName = 'User',
            LanguageLocaleKey = 'en_US',
            LocaleSidKey = 'en_US',
            ProfileId = p.Id,
            TimeZoneSidKey = 'Asia/Kolkata',
            Username = 'testu' + System.currentTimeMillis() + '@test.com'
        );
        insert u;
        
        insert new CRM_Admin_Assignment__c(
            Name='Last Assigned UserId',
            Last_Assigned_User__c=u.Id
        );


        // -------- Opportunity --------
        Opportunity opp = new Opportunity(
            Name = 'Original Opportunity',
            AccountId = acc.Id,
            StageName = 'Prospecting',
            CloseDate = Date.today().addDays(10),
            Unit__c = unit.Id
        );
        insert opp;

        // -------- Receipt --------
        Receipt__c rec = new Receipt__c(
            Opportunity__c = opp.Id,
            Amount__c = 10000,
            Payment_Type__c = 'Cash',
            Payment_Date__c = Date.today(),
            Receipt_Type__c = 'Payment',
            Type__c = 'Booking'
        );
        insert rec;
    }

    @isTest
    static void testCloneOpportunityAndCloseOld() {

        Opportunity oldOpp = [
            SELECT Id, Unit__c
            FROM Opportunity
            WHERE Name = 'Original Opportunity'
            LIMIT 1
        ];

        Test.startTest();
        Id newOppId =
            OpportunityCloneController.cloneOpportunityAndCloseOld(oldOpp.Id);
        Test.stopTest();

        // -------- Assertions --------

        Opportunity newOpp = [
            SELECT StageName, Old_Opportunity__c
            FROM Opportunity
            WHERE Id = :newOppId
        ];
        System.assertEquals('Qualification', newOpp.StageName);
        System.assertEquals(oldOpp.Id, newOpp.Old_Opportunity__c);

        Opportunity updatedOldOpp = [
            SELECT StageName, Is_Unit_Changed__c, New_Opportunity__c
            FROM Opportunity
            WHERE Id = :oldOpp.Id
        ];
        System.assertEquals('Closed Lost', updatedOldOpp.StageName);
        System.assertEquals(true, updatedOldOpp.Is_Unit_Changed__c);
        System.assertEquals(newOppId, updatedOldOpp.New_Opportunity__c);

        List<Receipt__c> newReceipts = [
            SELECT Id, Is_Carry_Forward__c
            FROM Receipt__c
            WHERE Opportunity__c = :newOppId
        ];
        System.assertEquals(1, newReceipts.size());
        System.assertEquals(true, newReceipts[0].Is_Carry_Forward__c);

        Product2 unit = [
            SELECT Unit_Status__c
            FROM Product2
            WHERE Id = :oldOpp.Unit__c
        ];
        System.assertEquals('Available', unit.Unit_Status__c);
    }
}