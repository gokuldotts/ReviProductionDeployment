@isTest
public class PropertyFiltersControllerTest {
    
    @testSetup
    static void setupData() {
        // Create Project
        Project__c proj = new Project__c(Name = 'Test Project', Active__c = true);
        insert proj;
        
        // Create Building
        Building__c build = new Building__c(Name = 'Test Building', Active__c = true);
        insert build;
        
        // Get RecordType 
        Id prodRecordTypeId = Schema.SObjectType.Product2.getRecordTypeInfosByName().get('Residential Unit').getRecordTypeId(); 
        
        // Create Product2 (Unit)
        Product2 prod = new Product2(
            Name = 'Test Unit',
            RecordTypeId = prodRecordTypeId,
            Project__c = proj.Id,
            Building__c = build.Id,
            Unit_Status__c = 'Available',
            View__c = 'North',
            Floor__c = '1',
            Direction__c = 'Burj Al Arab',
            Option_1__c = 'A',
            Option_2__c = 'A',
            Unit_Type__c = '2BHK',
            IsActive = true
        );
        insert prod;
    }
    
    @isTest
    static void testGetFilteredProducts_AllFilters() {
        Product2 prod = [SELECT Id,Name, Project__c, Building__c, Unit_Status__c, Floor__c, 
                         View__c, Direction__c, Unit_Type__c, Option_1__c, Option_2__c, RecordTypeId 
                         FROM Product2 LIMIT 1];
        
        Test.startTest();
        List<Product2> results = PropertyFiltersController.getFilteredProducts(
            prod.Project__c,
            prod.Building__c,
            prod.Unit_Status__c,
            prod.Floor__c,
            prod.View__c,
            prod.Direction__c,
            prod.RecordTypeId,
            prod.Option_1__c,
            prod.Option_2__c,
            prod.Unit_Type__c,
            prod.Name
        );
        Test.stopTest();
        
        System.assert(!results.isEmpty(), 'Expected filtered Product2 records');
        System.assertEquals(prod.Id, results[0].Id, 'Expected same product back');
    }
    
    @isTest
    static void testGetFilteredProducts_NoFilters() {
        Test.startTest();
        List<Product2> results = PropertyFiltersController.getFilteredProducts(
            null, null, null, null, null, null, null, null, null, null,null
        );
        Test.stopTest();
        
        System.assert(results.size() > 0, 'Should return products when no filters are passed');
    }
    
    @isTest
    static void testLoadAllFilterOptions() {
        Test.startTest();
        PropertyFiltersController.FilterOptionsWrapper wrap = PropertyFiltersController.loadAllFilterOptions();
        Test.stopTest();
        
        System.assertNotEquals(null, wrap, 'Wrapper should not be null');
        System.assert(wrap.projects.size() > 0, 'Projects list should not be empty');
        System.assert(wrap.buildings.size() > 0, 'Buildings list should not be empty');
        System.assert(wrap.unitStatus.size() > 0, 'Unit Status options should be present');
    }
}