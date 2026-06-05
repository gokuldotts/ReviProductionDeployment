@IsTest
private class BrokerNOCControllerTest {

    @TestSetup
    static void setupData() {

        Project__c project = new Project__c(
            Name = 'MAS Barsha Residency'
        );
        insert project;

        Product2 prod = new Product2(
            Name = 'Unit 101',
            IsActive = true,
            Unit_Type__c = '3A',
            Unit_Status__c = 'Available',
            Project__c = project.Id
        );
        insert prod;

        Broker__c broker = new Broker__c(
            Name = 'Test Broker',
            Project_Name__c = 'MAS Barsha Residency',
            Status__c = 'Pending for Approval',
            Approver__c = UserInfo.getUserId()
        );
        insert broker;
    }

    private static Broker__c getBroker() {
        return [
            SELECT Id, Name, Status__c
            FROM Broker__c
            LIMIT 1
        ];
    }

    @IsTest
    static void testConstructorWithProducts() {

        Broker__c broker = getBroker();

        PageReference pageRef = Page.BrokerNOC; // replace with actual VF page name
        pageRef.getParameters().put('id', broker.Id);

        Test.setCurrentPage(pageRef);

        Test.startTest();

        BrokerNOCController controller =
            new BrokerNOCController();

        Test.stopTest();

        System.assertEquals(
            'Test Broker',
            controller.companyName
        );

        System.assertEquals(
            'MAS Barsha Residency',
            controller.projectName
        );

        System.assertNotEquals(
            null,
            controller.unitList
        );

        System.assertEquals(
            1,
            controller.unitList.size()
        );

        System.assertEquals(
            '3A',
            controller.unitList[0].unitType
        );
    }

    @IsTest
    static void testConstructorWithoutProductsUsesDefaults() {

        Broker__c broker = new Broker__c(
            Name = 'Default Broker',
            Project_Name__c = 'No Products Project',
            Status__c = 'Pending for Approval',
            Approver__c = UserInfo.getUserId()
        );
        insert broker;

        PageReference pageRef = Page.BrokerNOC; // replace with actual VF page name
        pageRef.getParameters().put('id', broker.Id);

        Test.setCurrentPage(pageRef);

        Test.startTest();

        BrokerNOCController controller =
            new BrokerNOCController();

        Test.stopTest();

        System.assertEquals(
            2,
            controller.unitList.size(),
            'Default units should be added'
        );

        System.assertEquals(
            'One bed',
            controller.unitList[0].unitType
        );

        System.assertEquals(
            'Two bed',
            controller.unitList[1].unitType
        );
    }

    @IsTest
    static void testFormatCurrency() {

        System.assertEquals(
            'AED 0',
            BrokerNOCController.formatCurrency(null)
        );

        String formatted =
            BrokerNOCController.formatCurrency(1000);

        System.assert(
            formatted.contains('AED'),
            'Currency should contain AED'
        );
    }

    @IsTest
    static void testUpdateBrokerStatus() {

        Broker__c broker = getBroker();

        PageReference pageRef = Page.BrokerNOC; // replace with actual VF page name
        pageRef.getParameters().put('id', broker.Id);

        Test.setCurrentPage(pageRef);

        BrokerNOCController controller =
            new BrokerNOCController();

        Test.startTest();

        BrokerNOCController.updateBrokerStatus();

        Test.stopTest();

        Broker__c updatedBroker = [
            SELECT Status__c
            FROM Broker__c
            WHERE Id = :broker.Id
        ];

        System.assertEquals(
            'NOC Generated',
            updatedBroker.Status__c
        );
    }

    @IsTest
    static void testWrapperClass() {

        BrokerNOCController.UnitWrapper wrapper =
            new BrokerNOCController.UnitWrapper(
                'One Bed',
                '101',
                'AED 1000000'
            );

        System.assertEquals(
            'One Bed',
            wrapper.unitType
        );

        System.assertEquals(
            '101',
            wrapper.unitNumber
        );

        System.assertEquals(
            'AED 1000000',
            wrapper.price
        );
    }
}