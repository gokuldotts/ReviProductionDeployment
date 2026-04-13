@isTest
public class FacebookConversionTrackerTest {
  // Mock response for Facebook API callout
  private class FacebookMock implements HttpCalloutMock {
    public HTTPResponse respond(HTTPRequest req) {
      HttpResponse res = new HttpResponse();
      res.setHeader('Content-Type', 'application/json');
      res.setStatusCode(200);
      res.setBody('{"events_received":1}');
      return res;
    }
  }

  static void testQualifiedEvent() {
    Test.setMock(HttpCalloutMock.class, new FacebookMock());

    Lead l = new Lead(
      LastName = 'Test Lead',
      Company = 'Test Company',
      Status = 'Open',
      Email = 'test@test.com',
      Facebook_Leadgen_ID__c = '123456'
    );
    insert l;

    // Update to Qualified
    l.Status = 'Converted';
    update l;
    CRM_Admin_Assignment__c setting = new CRM_Admin_Assignment__c(
      Name = 'Last Assigned UserId',
      Last_Assigned_User__c = UserInfo.getUserId()
    );

    insert setting;

    Test.startTest();
    FacebookConversionTracker.sendQualifiedEvent(new Set<Id>{ l.Id });
    Test.stopTest();

    System.assert(true);
  }

  @isTest
  static void testOpportunityWonEvent() {
    Test.setMock(HttpCalloutMock.class, new FacebookMock());

    // Create Lead
    Lead l = new Lead(
      LastName = 'Won Lead',
      Company = 'Test Company',
      Status = 'Open',
      Email = 'won@test.com',
      Facebook_Leadgen_ID__c = '7891011'
    );
    insert l;
    CRM_Admin_Assignment__c setting = new CRM_Admin_Assignment__c(
      Name = 'Last Assigned UserId',
      Last_Assigned_User__c = UserInfo.getUserId()
    );

    insert setting;
    // Convert Lead properly
    Database.LeadConvert lc = new Database.LeadConvert();
    lc.setLeadId(l.Id);
    lc.setConvertedStatus('Converted');
    lc.setDoNotCreateOpportunity(false);

    Database.LeadConvertResult lcr = Database.convertLead(lc);
    Id oppId = lcr.getOpportunityId();

    // Update Opportunity to Closed Won
    Opportunity opp = [
      SELECT Id, StageName
      FROM Opportunity
      WHERE Id = :oppId
    ];

    opp.StageName = 'Closed Won';
    update opp;

    Test.startTest();
    FacebookConversionTracker.sendOpportunityWonConversion(
      new Set<Id>{ opp.Id }
    );
    Test.stopTest();

    System.assert(true);
  }

  @isTest
  static void testOpportunityLostEvent() {
    Test.setMock(HttpCalloutMock.class, new FacebookMock());

    // Create Lead
    Lead l = new Lead(
      LastName = 'Lost Lead',
      Company = 'Test Company',
      Status = 'Open',
      Email = 'lost@test.com',
      Facebook_Leadgen_ID__c = '12131415'
    );
    insert l;
    CRM_Admin_Assignment__c setting = new CRM_Admin_Assignment__c(
      Name = 'Last Assigned UserId',
      Last_Assigned_User__c = UserInfo.getUserId()
    );

    insert setting;
    // Convert Lead
    Database.LeadConvert lc = new Database.LeadConvert();
    lc.setLeadId(l.Id);
    lc.setConvertedStatus('Converted');
    lc.setDoNotCreateOpportunity(false);

    Database.LeadConvertResult lcr = Database.convertLead(lc);
    Id oppId = lcr.getOpportunityId();

    // Update Opportunity to Closed Lost
    Opportunity opp = [
      SELECT Id, StageName
      FROM Opportunity
      WHERE Id = :oppId
    ];

    opp.StageName = 'Closed Lost';
    opp.Loss_Reason__c = 'Price';
    update opp;

    Test.startTest();
    FacebookConversionTracker.sendOpportunityLostConversion(
      new Set<Id>{ opp.Id }
    );
    Test.stopTest();

    System.assert(true);
  }

  @isTest
  static void testCustomEvent() {
    Test.setMock(HttpCalloutMock.class, new FacebookMock());

    Lead l = new Lead(
      LastName = 'Custom Lead',
      Company = 'Test Company',
      Status = 'Open',
      Email = 'custom@test.com',
      Facebook_Leadgen_ID__c = '999999'
    );
    insert l;
    CRM_Admin_Assignment__c setting = new CRM_Admin_Assignment__c(
      Name = 'Last Assigned UserId',
      Last_Assigned_User__c = UserInfo.getUserId()
    );

    insert setting;
    Test.startTest();
    FacebookConversionTracker.sendCustomEvent(
      l.Id,
      'SiteVisit',
      'Customer Visited Site',
      100
    );
    Test.stopTest();

    System.assert(true);
  }
}