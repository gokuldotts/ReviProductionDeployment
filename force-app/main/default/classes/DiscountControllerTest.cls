@IsTest
public class DiscountControllerTest {

    @testSetup
    static void setupData() {
        CRM_Admin_Assignment__c setting = new CRM_Admin_Assignment__c();
        setting.Name = 'Last Assigned UserId';
        setting.Last_Assigned_User__c = UserInfo.getUserId();
        insert setting;

        // Create Unit
      Product2 unit = new Product2(
            Name = 'Test Product',
            Family = 'Test Family',
            isActive = true
        );
        insert unit;

        // Create Opportunity
        Opportunity opp = new Opportunity(
            Name = 'Test Opportunity',
            StageName = 'Prospecting',
            CloseDate = Date.today(),
            Unit__c = unit.Id,
            Payment_Type__c = 'Cash',
            Payment_Plans__c = '50-50 Payment Plan'
        );
        insert opp;

        // Payment Plan Line
        Payment_Plan__c plan = new Payment_Plan__c(Name='50-50 Payment Plan',Unit__c=unit.Id);
        insert plan;
        
        // Create Payment Plan Line
        Payment_Plan_Line__c planLine = new Payment_Plan_Line__c(Name = 'Line 1',Payment_Plan__c = plan.Id,
                                                                 Percentage__c = 50,Days__c = 10);
        insert planLine;

        // Discount
        Discount__c discount = new Discount__c(
            Opportunity__c = opp.Id,
            Unit__c = unit.Id,
            Unit_Base_Price__c = 100000,
            Unit_Market_Price__c = 120000,
            Percentage_Discount__c = 5,
            Final_Agreed_Price__c = 95000,
            Management_Total_Discount__c = 5000
        );
        insert discount;
        List<Charge__c> charges = new List<Charge__c>();
        
        charges.add(new Charge__c(
            Name = 'Initial Oqood Fees',
            Charge_Type__c = 'Cash Charge',
            ERES_Fee__c = 500,
            Amount__c = 1000
        ));
        
        charges.add(new Charge__c(
            Name = 'Mortgage Registration Fee',
            Charge_Type__c = 'Mortgage Charge',
            Amount__c = 2000
        ));
        
        insert charges;
    }

    // -------------------------------
    // Test getDetails - Opportunity
    // -------------------------------
    @IsTest
    static void testGetDetailsOpportunity() {
        Opportunity opp = [SELECT Id FROM Opportunity LIMIT 1];

        Test.startTest();
        DiscountController.DiscountWrapper wrap =
            DiscountController.getDetails(opp.Id);
        Test.stopTest();

        System.assertNotEquals(null, wrap);
        System.assertEquals('Opportunity', wrap.objectName);
        System.assertEquals(opp.Id, wrap.opportunityId);
        System.assertNotEquals(null, wrap.unitId);
    }

    // -------------------------------
    // Test getDetails - Discount__c
    // -------------------------------
    @IsTest
    static void testGetDetailsDiscount() {
        Discount__c dis = [SELECT Id FROM Discount__c LIMIT 1];

        Test.startTest();
        DiscountController.DiscountWrapper wrap =
            DiscountController.getDetails(dis.Id);
        Test.stopTest();

        System.assertNotEquals(null, wrap);
        System.assertEquals('Discount__c', wrap.objectName);
        System.assertEquals(dis.Id, wrap.discountId);
        System.assertNotEquals(null, wrap.opportunityId);
    }

    // -------------------------------
    // Test saveDiscount
    // -------------------------------
    @IsTest
    static void testSaveDiscount() {
        Opportunity opp = [SELECT Id FROM Opportunity LIMIT 1];

        Discount__c discount = new Discount__c(
            Opportunity__c = opp.Id,
            Percentage_Discount__c = 10
        );

        // Mock payment line items (same as LWC sends)
        List<Map<String, Object>> paymentLineItems = new List<Map<String, Object>>();
        Map<String, Object> row2 = new Map<String, Object>{
            'Amount__c' => 75000,
            'Percentage__c' => '75',
            'Name' => 'Upon Handover',
            'Due_Date__c' => '2026-09-09',
            'Sequence_Number__c' => '2'
        };

        paymentLineItems.add(row2);

        Test.startTest();
        DiscountController.saveDiscount(discount, paymentLineItems);
        Test.stopTest();

        // Verify Discount saved
        Discount__c savedDiscount =
            [SELECT Id FROM Discount__c WHERE Opportunity__c = :opp.Id LIMIT 1];
        System.assertNotEquals(null, savedDiscount);

    }
    @IsTest
    static void testCreateChargesOnOpp_Cash() {
        
        // Fetch Discount
        Discount__c dis = [
            SELECT Id, Approval_Status__c, Opportunity__c
            FROM Discount__c
            LIMIT 1
        ];
        
        // Simulate OLD MAP (before update)
        Discount__c oldDis = dis.clone(false, false, false, false);
        oldDis.Approval_Status__c = 'Pending';
        
        Map<Id, Discount__c> oldMap = new Map<Id, Discount__c>{
            dis.Id => oldDis
                };
                    
                    // Update discount to Approved
                    dis.Approval_Status__c = 'Approved';
        update dis;
        
        Test.startTest();
        DiscountTriggerHelper.createChargesOnOpp(
            new List<Discount__c>{ dis },
            oldMap
        );
        Test.stopTest();
        
        // Verify Opportunity Charges created
        List<Opportunity_Charge__c> oppCharges = [
            SELECT Id, Opportunity__c, Amount__c
            FROM Opportunity_Charge__c
            WHERE Opportunity__c = :dis.Opportunity__c
        ];
        
        System.assert(
            oppCharges.size() > 0,
            'Opportunity Charges should be created after approval'
        );
    }

}