/**
 * Test class for BrokerAgreementNOCTrigger / BrokerAgreementNOCTriggerHandler.
 *
 * Covers: insert, bulk insert, update (change product, nullify), delete, undelete,
 * and edge case of a NOC with no products linked.
 *
 * Setup note: Broker_Agreement_NOC__c is a Master-Detail child of Project__c,
 * so every NOC record requires a parent Project__c.
 */
@IsTest
private class BrokerAgreementNOCTriggerHandlerTest {

    // ─── test data ──────────────────────────────────────────────────────────

    @TestSetup
    static void setupTestData() {
        Project__c project = new Project__c(Name = 'Test Project');
        insert project;

        List<Product2> products = new List<Product2>{
            new Product2(Name = 'Test Product 1', IsActive = true),
            new Product2(Name = 'Test Product 2', IsActive = true)
        };
        insert products;
    }

    // ─── helper ─────────────────────────────────────────────────────────────

    private static Project__c getProject() {
        return [SELECT Id FROM Project__c WHERE Name = 'Test Project' LIMIT 1];
    }

    private static Product2 getProduct(String name) {
        return [SELECT Id, Tagged_NOC_Count__c FROM Product2 WHERE Name = :name LIMIT 1];
    }

    // ─── insert scenarios ───────────────────────────────────────────────────

    @IsTest
    static void insertUnit1OnlyCountIsOne() {
        Project__c project = getProject();
        Product2 p1 = getProduct('Test Product 1');

        Test.startTest();
        insert new Broker_Agreement_NOC__c(Project__c = project.Id, Unit_1_del__c = p1.Id);
        Test.stopTest();

        System.assertEquals(
            1,
            getProduct('Test Product 1').Tagged_NOC_Count__c,
            'Count should be 1 after one NOC references p1 via Unit_1'
        );
    }

    @IsTest
    static void insertUnit2OnlyCountIsOne() {
        Project__c project = getProject();
        Product2 p1 = getProduct('Test Product 1');

        Test.startTest();
        insert new Broker_Agreement_NOC__c(Project__c = project.Id, Unit_2_del__c = p1.Id);
        Test.stopTest();

        System.assertEquals(
            1,
            getProduct('Test Product 1').Tagged_NOC_Count__c,
            'Count should be 1 after one NOC references p1 via Unit_2'
        );
    }

    @IsTest
    static void insertBothUnitsSameProductCountIsTwo() {
        Project__c project = getProject();
        Product2 p1 = getProduct('Test Product 1');

        Test.startTest();
        insert new Broker_Agreement_NOC__c(
            Project__c = project.Id,
            Unit_1_del__c = p1.Id,
            Unit_2_del__c = p1.Id
        );
        Test.stopTest();

        System.assertEquals(
            2,
            getProduct('Test Product 1').Tagged_NOC_Count__c,
            'Each lookup field counts independently; same product in both units should yield 2'
        );
    }

    @IsTest
    static void insertThreeNocsUnit1CountIsThree() {
        Project__c project = getProject();
        Product2 p1 = getProduct('Test Product 1');

        Test.startTest();
        List<Broker_Agreement_NOC__c> nocs = new List<Broker_Agreement_NOC__c>();
        for (Integer i = 0; i < 3; i++) {
            nocs.add(new Broker_Agreement_NOC__c(Project__c = project.Id, Unit_1_del__c = p1.Id));
        }
        insert nocs;
        Test.stopTest();

        System.assertEquals(
            3,
            getProduct('Test Product 1').Tagged_NOC_Count__c,
            'Three NOC records all referencing p1 via Unit_1 should yield count = 3'
        );
    }

    @IsTest
    static void insertNoProductLinkedNoException() {
        Project__c project = getProject();

        Test.startTest();
        insert new Broker_Agreement_NOC__c(Project__c = project.Id);
        Test.stopTest();

        // Verify no exception was thrown and no Product2 was incorrectly updated
        for (Product2 p : [SELECT Tagged_NOC_Count__c FROM Product2]) {
            System.assertEquals(
                null,
                p.Tagged_NOC_Count__c,
                'Products should remain untouched when NOC has no unit lookups'
            );
        }
    }

    // ─── update scenarios ───────────────────────────────────────────────────

    @IsTest
    static void updateChangeUnit1ProductUpdatesOldAndNew() {
        Project__c project = getProject();
        Product2 p1 = getProduct('Test Product 1');
        Product2 p2 = getProduct('Test Product 2');

        Broker_Agreement_NOC__c noc = new Broker_Agreement_NOC__c(
            Project__c = project.Id,
            Unit_1_del__c = p1.Id
        );
        insert noc;

        Test.startTest();
        noc.Unit_1_del__c = p2.Id;
        update noc;
        Test.stopTest();

        System.assertEquals(
            0,
            getProduct('Test Product 1').Tagged_NOC_Count__c,
            'P1 count should drop to 0 after Unit_1 is reassigned away from it'
        );
        System.assertEquals(
            1,
            getProduct('Test Product 2').Tagged_NOC_Count__c,
            'P2 count should become 1 after Unit_1 is assigned to it'
        );
    }

    @IsTest
    static void updateNullifyUnit1CountDropsToZero() {
        Project__c project = getProject();
        Product2 p1 = getProduct('Test Product 1');

        Broker_Agreement_NOC__c noc = new Broker_Agreement_NOC__c(
            Project__c = project.Id,
            Unit_1_del__c = p1.Id
        );
        insert noc;

        Test.startTest();
        noc.Unit_1_del__c = null;
        update noc;
        Test.stopTest();

        System.assertEquals(
            0,
            getProduct('Test Product 1').Tagged_NOC_Count__c,
            'Count should drop to 0 after Unit_1 is nullified'
        );
    }

    @IsTest
    static void updateNullifyUnit2CountDropsToZero() {
        Project__c project = getProject();
        Product2 p1 = getProduct('Test Product 1');

        Broker_Agreement_NOC__c noc = new Broker_Agreement_NOC__c(
            Project__c = project.Id,
            Unit_2_del__c = p1.Id
        );
        insert noc;

        Test.startTest();
        noc.Unit_2_del__c = null;
        update noc;
        Test.stopTest();

        System.assertEquals(
            0,
            getProduct('Test Product 1').Tagged_NOC_Count__c,
            'Count should drop to 0 after Unit_2 is nullified'
        );
    }

    @IsTest
    static void updateChangeUnit2ProductUpdatesOldAndNew() {
        Project__c project = getProject();
        Product2 p1 = getProduct('Test Product 1');
        Product2 p2 = getProduct('Test Product 2');

        Broker_Agreement_NOC__c noc = new Broker_Agreement_NOC__c(
            Project__c = project.Id,
            Unit_2_del__c = p1.Id
        );
        insert noc;

        Test.startTest();
        noc.Unit_2_del__c = p2.Id;
        update noc;
        Test.stopTest();

        System.assertEquals(
            0,
            getProduct('Test Product 1').Tagged_NOC_Count__c,
            'P1 count should drop to 0 after Unit_2 is reassigned'
        );
        System.assertEquals(
            1,
            getProduct('Test Product 2').Tagged_NOC_Count__c,
            'P2 count should become 1 after Unit_2 is assigned to it'
        );
    }

    // ─── delete scenario ────────────────────────────────────────────────────

    @IsTest
    static void deleteDecrementsCount() {
        Project__c project = getProject();
        Product2 p1 = getProduct('Test Product 1');

        Broker_Agreement_NOC__c noc = new Broker_Agreement_NOC__c(
            Project__c = project.Id,
            Unit_1_del__c = p1.Id
        );
        insert noc;

        Test.startTest();
        delete noc;
        Test.stopTest();

        System.assertEquals(
            0,
            getProduct('Test Product 1').Tagged_NOC_Count__c,
            'Count should drop to 0 after the NOC record is deleted'
        );
    }

    @IsTest
    static void deleteMultipleNocsOneDeletedCountDecrementsByOne() {
        Project__c project = getProject();
        Product2 p1 = getProduct('Test Product 1');

        List<Broker_Agreement_NOC__c> nocs = new List<Broker_Agreement_NOC__c>{
            new Broker_Agreement_NOC__c(Project__c = project.Id, Unit_1_del__c = p1.Id),
            new Broker_Agreement_NOC__c(Project__c = project.Id, Unit_1_del__c = p1.Id)
        };
        insert nocs;

        Test.startTest();
        delete nocs[0];
        Test.stopTest();

        System.assertEquals(
            1,
            getProduct('Test Product 1').Tagged_NOC_Count__c,
            'Count should be 1 after deleting one of two NOCs referencing p1'
        );
    }

    // ─── undelete scenario ──────────────────────────────────────────────────

    @IsTest
    static void undeleteRestoresCount() {
        Project__c project = getProject();
        Product2 p1 = getProduct('Test Product 1');

        Broker_Agreement_NOC__c noc = new Broker_Agreement_NOC__c(
            Project__c = project.Id,
            Unit_1_del__c = p1.Id
        );
        insert noc;
        delete noc;

        // Validate count is 0 after delete (pre-condition)
        System.assertEquals(
            0,
            getProduct('Test Product 1').Tagged_NOC_Count__c,
            'Pre-condition: count should be 0 after delete'
        );

        Test.startTest();
        undelete noc;
        Test.stopTest();

        System.assertEquals(
            1,
            getProduct('Test Product 1').Tagged_NOC_Count__c,
            'Count should be restored to 1 after the NOC is undeleted'
        );
    }
}