public with sharing class FacebookConversionTracker {
	// Read settings once
	private static final Facebook_Integration_Settings__mdt SETTINGS = Facebook_Integration_Settings__mdt.getInstance(
		'Production'
	);

	private static final String PIXEL_ID = SETTINGS.Pixel_ID__c;
	private static final String CONVERSION_API_TOKEN = SETTINGS.Conversion_API_Token__c;

	// Send event when lead is qualified
	@Future(callout=true)
	public static void sendQualifiedEvent(Set<Id> leadIds) {
		try {
			List<Lead> leads = [
				SELECT
					Id,
					Email,
					Phone,
					FirstName,
					LastName,
					Facebook_Leadgen_ID__c,
					Company,
					Primary_Mobile_Number__c,
					Primary_Mobile_Code__c,
					No_of_Bedroom__c
				FROM Lead
				WHERE Id IN :leadIds
			];

			for (Lead lead : leads) {
				if (String.isBlank(lead.Facebook_Leadgen_ID__c)) {
					continue;
				}

				sendEventToFacebook(
					lead,
					lead.Facebook_Leadgen_ID__c,
					'CompleteRegistration',
					'Lead - Converted to Opportunity',
					null
				);
			}
		} catch (Exception e) {
			System.debug('Error sending qualified event: ' + e.getMessage());
		}
	}

	// Send event when lead is converted to opportunity
	@Future(callout=true)
	public static void sendOpportunityWonConversion(Set<Id> opportunityIds) {
		try {
			List<Opportunity> opportunities = [
				SELECT Id, AccountId, Total_Unit_Price__c
				FROM Opportunity
				WHERE Id IN :opportunityIds
			];

			Set<Id> accountIds = new Set<Id>();
			for (Opportunity opp : opportunities) {
				if (opp.AccountId != null) {
					accountIds.add(opp.AccountId);
				}
			}

			Map<Id, Lead> accountToLeadMap = new Map<Id, Lead>();

			if (!accountIds.isEmpty()) {
				for (Lead l : [
					SELECT
						Id,
						Email,
						Phone,
						FirstName,
						LastName,
						Facebook_Leadgen_ID__c,
						Company,
						Primary_Mobile_Number__c,
						Primary_Mobile_Code__c,
						No_of_Bedroom__c,
						ConvertedAccountId
					FROM Lead
					WHERE ConvertedAccountId IN :accountIds
				]) {
					accountToLeadMap.put(l.ConvertedAccountId, l);
				}
			}

			for (Opportunity opp : opportunities) {
				Lead lead = accountToLeadMap.get(opp.AccountId);

				if (
					lead == null || String.isBlank(lead.Facebook_Leadgen_ID__c)
				) {
					continue;
				}

				sendEventToFacebook(
					lead,
					lead.Facebook_Leadgen_ID__c,
					'Purchase',
					'Opportunity Won',
					opp?.Total_Unit_Price__c
				);
			}
		} catch (Exception e) {
			System.debug(
				'Error sending opportunity conversion: ' + e.getMessage()
			);
		}
	}

	// Send event when lead is converted to opportunity
	@Future(callout=true)
	public static void sendOpportunityLostConversion(Set<Id> opportunityIds) {
		try {
			List<Opportunity> opportunities = [
				SELECT Id, AccountId, Total_Unit_Price__c
				FROM Opportunity
				WHERE Id IN :opportunityIds
			];

			Set<Id> accountIds = new Set<Id>();
			for (Opportunity opp : opportunities) {
				if (opp.AccountId != null) {
					accountIds.add(opp.AccountId);
				}
			}

			Map<Id, Lead> accountToLeadMap = new Map<Id, Lead>();

			if (!accountIds.isEmpty()) {
				for (Lead l : [
					SELECT
						Id,
						Email,
						Phone,
						FirstName,
						LastName,
						Facebook_Leadgen_ID__c,
						Company,
						Primary_Mobile_Number__c,
						Primary_Mobile_Code__c,
						No_of_Bedroom__c,
						ConvertedAccountId
					FROM Lead
					WHERE ConvertedAccountId IN :accountIds
				]) {
					accountToLeadMap.put(l.ConvertedAccountId, l);
				}
			}

			for (Opportunity opp : opportunities) {
				Lead lead = accountToLeadMap.get(opp.AccountId);

				if (
					lead == null || String.isBlank(lead.Facebook_Leadgen_ID__c)
				) {
					continue;
				}

				sendEventToFacebook(
					lead,
					lead.Facebook_Leadgen_ID__c,
					'OpportunityLost',
					'Opportunity Lost',
					opp.Total_Unit_Price__c
				);
			}
		} catch (Exception e) {
			System.debug(
				'Error sending opportunity conversion: ' + e.getMessage()
			);
		}
	}
	// Send custom event for any other milestone
	@future(callout=true)
	public static void sendCustomEvent(
		Id leadId,
		String eventName,
		String eventDescription,
		Decimal value
	) {
		try {
			Lead lead = [
				SELECT
					Id,
					Email,
					Phone,
					FirstName,
					LastName,
					Facebook_Leadgen_ID__c,
					Company,
					Primary_Mobile_Number__c,
					Primary_Mobile_Code__c,
					No_of_Bedroom__c
				FROM Lead
				WHERE Id = :leadId
				LIMIT 1
			];

			String leadgenId = lead.Facebook_Leadgen_ID__c;

			if (String.isBlank(leadgenId)) {
				System.debug('No leadgen_id found');
				return;
			}

			sendEventToFacebook(
				lead,
				leadgenId,
				eventName,
				eventDescription,
				value
			);
		} catch (Exception e) {
			System.debug('Error sending custom event: ' + e.getMessage());
		}
	}

	private static void sendEventToFacebook(
		Lead lead,
		String leadgenId,
		String eventName,
		String contentName,
		Decimal value
	) {
		String className = 'FacebookConversionTracker';
		String methodName = 'sendEventToFacebook';

		HttpResponse res;
		Exception calloutException;

		try {
			// Build user data
			Map<String, Object> userData = new Map<String, Object>{
				'em' => hashData(lead.Email),
				'ph' => hashData(cleanPhone(lead.Phone)),
				'fn' => hashData(lead.FirstName),
				'ln' => hashData(lead.LastName),
				'lead_id' => leadgenId
			};

			// Build custom data
			Map<String, Object> customData = new Map<String, Object>{
				'content_name' => contentName,
				'content_category' => 'Lead Conversion',
				'event_source' => 'crm',
				'lead_event_source' => 'Salesforce'
			};

			if (value != null && value > 0) {
				customData.put('currency', 'AED');
				customData.put('value', value);
			}
			if (value == null || value <= 0) {
				customData.put('currency', 'AED');
				customData.put('value', 100);
			}

			Map<String, Object> eventData = new Map<String, Object>{
				'event_name' => eventName,
				'event_time' => DateTime.now().getTime() / 1000,
				'action_source' => 'system_generated',
				'user_data' => userData,
				'custom_data' => customData
			};

			Map<String, Object> payload = new Map<String, Object>{
				'data' => new List<Object>{ eventData }
			};

			String requestBody = JSON.serialize(payload);

			HttpRequest req = new HttpRequest();
			req.setEndpoint(
				'https://graph.facebook.com/v19.0/' +
					PIXEL_ID +
					'/events?access_token=' +
					CONVERSION_API_TOKEN
			);
			req.setMethod('POST');
			req.setHeader('Content-Type', 'application/json');
			req.setBody(requestBody);
			req.setTimeout(30000);

			Http http = new Http();
			res = http.send(req);

			System.debug('Facebook Conversion Response: ' + res.getBody());
			System.debug('Status Code: ' + res.getStatusCode());

			APILogger.logCallout(requestBody, res, null, className, methodName);
		} catch (Exception e) {
			calloutException = e;

			System.debug('Facebook API Exception: ' + e.getMessage());

			APILogger.logCallout(null, null, e, className, methodName);
		} finally {
			// Insert logs outside try-catch
			APILogger.insertLogs();
		}
	}

	private static String hashData(String data) {
		if (String.isBlank(data)) {
			return '';
		}
		String normalized = data.toLowerCase().trim();
		Blob hash = Crypto.generateDigest('SHA-256', Blob.valueOf(normalized));
		return EncodingUtil.convertToHex(hash);
	}

	private static String cleanPhone(String phone) {
		if (String.isBlank(phone)) {
			return '';
		}
		return phone.replaceAll('[^0-9]', '');
	}
}
