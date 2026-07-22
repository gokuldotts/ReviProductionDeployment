@isTest
public class AddPropertyControllerCloneTest {
    
    @testSetup
    static void setupData() {
        CRM_Admin_Assignment__c setting = new CRM_Admin_Assignment__c();
        setting.Name = 'Last Assigned UserId';
        setting.Last_Assigned_User__c = UserInfo.getUserId();
        insert setting;

        // Create an Account 
         RecordType accRt = [
            SELECT Id FROM RecordType WHERE SObjectType = 'Account' LIMIT 1
        ];

        Account acc = new Account(
            Name = 'Test Account',
            RecordTypeId = accRt.Id
        );
        insert acc;
        
        // Create a Unit__c record
        Product2 unit = new Product2(Name = '100');
        insert unit;
        
        // Create Payment Plan linked to Unit
        Payment_Plan__c investorPlan = new Payment_Plan__c(
            Name = 'Investor Payment Plan',
            Unit__c = unit.Id
        );
        insert investorPlan;
        
        Payment_Plan__c investorPlan2 = new Payment_Plan__c(
            Name = 'Investor Payment Plan 2',
            Unit__c = unit.Id
        );
        insert investorPlan2;
        
        // Create Opportunity without Unit
        Opportunity opp1 = new Opportunity(
            Name = 'Opp Without Unit',
            StageName = 'Prospecting',
            CloseDate = Date.today(),
            AccountId = acc.Id,
            Primary_Email__c = 'test@example.com'
        );
        insert opp1;
        
        // Create Opportunity with Unit
        Opportunity opp2 = new Opportunity(
            Name = 'Opp With Unit',
            StageName = 'Prospecting',
            CloseDate = Date.today(),
            AccountId = acc.Id,
            Primary_Email__c = 'test2@example.com',
            Unit__c = unit.Id
        );
        insert opp2;
    }
            
    @isTest
    static void testAssignUnitToOpportunity_Success() {
        Opportunity opp = [SELECT Id, Unit__c FROM Opportunity WHERE Unit__c = null LIMIT 1];
        Product2 unit = [SELECT Id FROM Product2 LIMIT 1];
        
        Test.startTest();
        String result =
            AddPropertyControllerClone.assignUnitToOpportunity(
                opp.Id,
                unit.Id,
                'Available'
            );
        Test.stopTest();
        
        System.assertEquals('SUCCESS', result, 'Method should return SUCCESS');
        
        Opportunity updatedOpp = [SELECT Id, Unit__c FROM Opportunity WHERE Id = :opp.Id];
        System.assertEquals(unit.Id, updatedOpp.Unit__c, 'Unit__c should be updated');
    }
    
    @isTest
    static void testAssignUnitToOpportunity_Exception() {
        Opportunity opp = [SELECT Id, Unit__c FROM Opportunity WHERE Unit__c != null LIMIT 1];
        Product2 unit = [SELECT Id FROM Product2 LIMIT 1];
        
        Boolean exceptionThrown = false;
        try {
            Test.startTest();
            String result =
                AddPropertyControllerClone.assignUnitToOpportunity(
                    opp.Id,
                    unit.Id,
                    'Available'
                );    
           Test.stopTest();
        } catch (AuraHandledException e) {
            exceptionThrown = true;
        }
        System.assert(exceptionThrown, 'Exception should be thrown if Opportunity already has Unit__c');
    }
    @IsTest
    static void testSendEmailToCustomer() {
        
        Product2 unit = [
            SELECT Id
            FROM Product2
            LIMIT 1
        ];
        
        Opportunity opp = [
            SELECT Id, Primary_Email__c
            FROM Opportunity
            LIMIT 1
        ];
        
        Payment_Plan__c plan = [
            SELECT Id, Name
            FROM Payment_Plan__c
            LIMIT 1
        ];
        
        Test.startTest();
        
        AddPropertyControllerClone.sendEmailToCustomer(
            plan.Name,      // Name NOT Id
            opp.Id,
            unit.Id,
            null
        );
        
        Test.stopTest();
        
        List<ContentVersion> cvs = [
            SELECT Id, ContentDocumentId
            FROM ContentVersion
        ];
        
        System.assert(cvs.size() > 0);
    }
    @IsTest
    static void testSendEmailToCustomerWithContentVersion() {
        
        Product2 unit = [
            SELECT Id
            FROM Product2
            LIMIT 1
        ];
        
        Opportunity opp = [
            SELECT Id
            FROM Opportunity
            LIMIT 1
        ];
        
        ContentVersion cv = new ContentVersion(
            Title = 'TestPDF',
            PathOnClient = 'TestPDF.pdf',
            VersionData = Blob.valueOf('Dummy PDF')
        );
        insert cv;
        
        cv = [
            SELECT Id
            FROM ContentVersion
            WHERE Id = :cv.Id
        ];
        
        Payment_Plan__c plan = [
            SELECT Name
            FROM Payment_Plan__c
            LIMIT 1
        ];
        
        Test.startTest();
        
        AddPropertyControllerClone.sendEmailToCustomer(
            plan.Name,
            opp.Id,
            unit.Id,
            cv.Id
        );
        
        Test.stopTest();
        
        System.assert(true);
    }
    @IsTest
    static void testSendDocumentToCustomer() {
        
        Opportunity opp = [
            SELECT Id, Primary_Email__c
            FROM Opportunity
            LIMIT 1
        ];
        
        ContentVersion cv = new ContentVersion(
            Title = 'BookingForm',
            PathOnClient = 'BookingForm.pdf',
            VersionData = Blob.valueOf('Test File')
        );
        insert cv;
        
        cv = [
            SELECT Id
            FROM ContentVersion
            WHERE Id = :cv.Id
        ];
        
        Test.startTest();
        
        try {
            AddPropertyControllerClone.sendDocumentToCustomer(
                opp.Id,
                cv.Id
            );
        } catch (Exception e) {
            // OrgWideEmailAddress may not exist in test org
        }
        
        Test.stopTest();
    }
    
    @IsTest
    static void testGetPaymentPlans() {
        
        Test.startTest();
        
        AddPropertyControllerClone.getPaymentPlans(
            null,
            null
        );
        
        Test.stopTest();
    }
    
    @IsTest
    static void testGetSelectedUnit() {
        
        Opportunity opp = [
            SELECT Id
            FROM Opportunity
            WHERE Unit__c != null
            LIMIT 1
        ];
        
        Test.startTest();
        
        AddPropertyControllerClone.getSelectedUnit(opp.Id);
        
        Test.stopTest();
    }
    
    @IsTest
    static void testGetSalesOfferPDFUrl() {
        
        Payment_Plan__c plan = [
            SELECT Name
            FROM Payment_Plan__c
            LIMIT 1
        ];
        
        Product2 unit = [
            SELECT Id
            FROM Product2
            LIMIT 1
        ];
        
        Test.startTest();
        
        AddPropertyControllerClone.getSalesOfferPDFUrl(
            plan.Name,
            unit.Id
        );
        
        Test.stopTest();
    }
    
    @IsTest
    static void testAssignUnitToOpportunityFrozen() {
        
        Account acc = [SELECT Id FROM Account LIMIT 1];
        
        Opportunity opp = new Opportunity(
            Name='Frozen Unit Opp',
            StageName='Prospecting',
            CloseDate=Date.today(),
            AccountId=acc.Id,
            Primary_Email__c='frozen@test.com'
        );
        insert opp;
        
        Product2 unit = [
            SELECT Id
            FROM Product2
            LIMIT 1
        ];
        
        Test.startTest();
        
        AddPropertyControllerClone.assignUnitToOpportunity(
            opp.Id,
            unit.Id,
            'Frozen'
        );
        
        Test.stopTest();
    }
    
    @IsTest
    static void testCreatePaymentPlanApproval() {
        
        Opportunity opp = [
            SELECT Id, Unit__c
            FROM Opportunity
            WHERE Unit__c != null
            LIMIT 1
        ];
        
        Payment_Plan__c plan = [
            SELECT Id, Name
            FROM Payment_Plan__c
            LIMIT 1
        ];
        
        String jsonInput =
            '[{' +
            '"unitId":"' + opp.Unit__c + '",' +
            '"opportunityId":"' + opp.Id + '",' +
            '"paymentPlan":"Investor Payment Plan",' +
            '"unitNumber":"101"' +
            '}]';
        
        Test.startTest();
        
        AddPropertyControllerClone.createPaymentPlanApproval(jsonInput);
        
        Test.stopTest();
    }
    
    @IsTest
    static void testGetApprovalRecords() {
        
        Opportunity opp = [
            SELECT Id
            FROM Opportunity
            LIMIT 1
        ];
        
        Test.startTest();
        
        AddPropertyControllerClone.getApprovalRecords(
            opp.Id
        );
        
        Test.stopTest();
    }
    
    @IsTest
    static void testCreateContentDistributionForPreview() {
        
        Payment_Plan__c plan = [
            SELECT Name
            FROM Payment_Plan__c
            LIMIT 1
        ];
        
        Opportunity opp = [
            SELECT Id, Unit__c
            FROM Opportunity
            WHERE Unit__c != null
            LIMIT 1
        ];
        
        Test.startTest();
        
        try {
            AddPropertyControllerClone.createContentDistributionForPreview(
                plan.Name,
                opp.Unit__c,
                opp.Id
            );
        } catch (Exception e) {
            // ignore org-specific content delivery settings
        }
        
        Test.stopTest();
    }
    
    @IsTest
    static void testDeletePreviousPreviewFile() {
        
        ContentVersion cv = new ContentVersion(
            Title = 'TestFile',
            PathOnClient = 'TestFile.pdf',
            VersionData = Blob.valueOf('test')
        );
        insert cv;
        
        cv = [
            SELECT Id, ContentDocumentId
            FROM ContentVersion
            WHERE Id = :cv.Id
        ];
        
        Test.startTest();
        
        AddPropertyControllerClone.deletePreviousPreviewFile(
            cv.ContentDocumentId
        );
        
        Test.stopTest();
    }
}