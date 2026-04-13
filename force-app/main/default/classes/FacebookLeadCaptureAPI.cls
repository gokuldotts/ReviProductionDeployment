/**
 * @description        REST API class used to handle Facebook Lead Ads webhook integration.
 *                     - Handles webhook verification (GET)
 *                     - Processes incoming lead notifications (POST)
 *                     - Calls Facebook Graph API to fetch full lead details
 *                     - Creates Lead records in Salesforce
 *                     - Logs API callout details using APILogger utility class
 *
 * @last modified on   2026-03-04
 */
@RestResource(urlMapping='/FacebookLeadCapture/*')
global with sharing class FacebookLeadCaptureAPI {
	// Read settings once when class is loaded
	private static final Facebook_Integration_Settings__mdt SETTINGS = Facebook_Integration_Settings__mdt.getInstance(
		'Production'
	);

	private static final String PAGE_ACCESS_TOKEN = SETTINGS.Page_Access_Token__c;
	/**
	 * @description Handles incoming Facebook webhook POST request.
	 *              Extracts leadgen_id from payload and triggers lead processing.
	 *
	 */
	@HttpPost
	global static void doPost() {
		RestRequest req = RestContext.request;
		RestResponse res = RestContext.response;

		try {
			String body = req.requestBody.toString();
			System.debug('Webhook Body: ' + body);

			Map<String, Object> payload = (Map<String, Object>) JSON.deserializeUntyped(
				body
			);

			List<Object> entries = (List<Object>) payload.get('entry');

			for (Object entryObj : entries) {
				Map<String, Object> entry = (Map<String, Object>) entryObj;
				List<Object> changes = (List<Object>) entry.get('changes');

				for (Object changeObj : changes) {
					Map<String, Object> change = (Map<String, Object>) changeObj;
					Map<String, Object> value = (Map<String, Object>) change.get(
						'value'
					);

					// Get leadgen_id
					String leadgenId = (String) value.get('leadgen_id');
					System.debug('Leadgen ID: ' + leadgenId);

					if (leadgenId != null) {
						fetchAndCreateLead(leadgenId);
					}
				}
			}

			res.statusCode = 200;
			res.responseBody = Blob.valueOf('Success');
		} catch (Exception e) {
			System.debug('Error: ' + e.getMessage());
			res.statusCode = 500;
			res.responseBody = Blob.valueOf('Error: ' + e.getMessage());
		}
	}

	/**
	 * @description Fetches full lead details from Facebook Graph API
	 *              and creates a Lead record in Salesforce.
	 *
	 * @param leadgenId Facebook LeadGen ID received from webhook
	 */
	private static void fetchAndCreateLead(String leadgenId) {
		String url;
		HttpResponse httpRes;

		try {
			url = buildFacebookUrl(leadgenId);
			httpRes = executeFacebookCallout(url);

			APILogger.logCallout(
				url,
				httpRes,
				null,
				'FacebookLeadCaptureAPI',
				'fetchAndCreateLead'
			);

			if (httpRes.getStatusCode() == 200) {

				System.debug('Response body '+httpRes.getBody());
				Map<String, String> leadFields = parseLeadFields(
					httpRes.getBody()
				);
				createLeadRecord(leadFields, leadgenId);
			}
		} catch (Exception e) {
			APILogger.logCallout(
				url,
				httpRes,
				e,
				'FacebookLeadCaptureAPI',
				'fetchAndCreateLead'
			);

			System.debug('Error fetching lead: ' + e.getMessage());
		} finally {
			APILogger.insertLogs();
		}
	}

	private static String buildFacebookUrl(String leadgenId) {
		return 'https://graph.facebook.com/v19.0/' +
			leadgenId +
			'?fields=field_data&access_token=' +
			PAGE_ACCESS_TOKEN;
	}

	private static HttpResponse executeFacebookCallout(String url) {
		HttpRequest httpReq = new HttpRequest();
		httpReq.setEndpoint(url);
		httpReq.setMethod('GET');
		httpReq.setTimeout(30000);

		Http http = new Http();
		HttpResponse httpRes = http.send(httpReq);

		System.debug('Facebook Response: ' + httpRes.getBody());
		return httpRes;
	}
	private static Map<String, String> parseLeadFields(String responseBody) {
		Map<String, Object> leadData = (Map<String, Object>) JSON.deserializeUntyped(
			responseBody
		);

		List<Object> fieldData = (List<Object>) leadData.get('field_data');

		Map<String, String> leadFields = new Map<String, String>();

		for (Object fieldObj : fieldData) {
			Map<String, Object> field = (Map<String, Object>) fieldObj;
			String fieldName = (String) field.get('name');
			List<Object> values = (List<Object>) field.get('values');

			if (values != null && !values.isEmpty()) {
				leadFields.put(fieldName, (String) values[0]);
			}
		}

		System.debug('Lead Fields: ' + leadFields);
		return leadFields;
	}

	private static void createLeadRecord(
		Map<String, String> leadFields,
		String leadgenId
	) {
		String fullName = leadFields.get('full_name');
		String firstName = '';
		String lastName = '';

		if (String.isNotBlank(fullName)) {
			List<String> nameParts = fullName.trim().split(' ');

			if (nameParts.size() == 1) {
				// Only one name
				lastName = nameParts[0];
			} else {
				// Last word as LastName
				lastName = nameParts[nameParts.size() - 1];

				// Remaining words as FirstName
				for (Integer i = 0; i < nameParts.size() - 1; i++) {
					firstName += (i == 0 ? '' : ' ') + nameParts[i];
				}
			}
		} else {
			firstName = leadFields.get('first_name');
			lastName = leadFields.get('last_name');

			// If last name missing move first name to last name
			if (String.isBlank(lastName) && String.isNotBlank(firstName)) {
				lastName = firstName;
				firstName = '';
			}
		}

		Lead newLead = new Lead();
		newLead.FirstName = firstName;
		newLead.LastName = lastName;
		newLead.Email = leadFields.get('email');
		newLead.Company = String.isBlank(leadFields.get('company_name'))
			? ''
			: leadFields.get('company_name');
		newLead.LeadSource = 'Scalehub (Meta ads)';
		newLead.Description =
			'Captured from Facebook Lead Ad - LeadgenID: ' + leadgenId;
		newLead.Facebook_Leadgen_ID__c = leadgenId;
        newLead.Original_Lead_Received_Date__c = Date.today();
        newLead.Primary_Mobile_Number__c = leadFields.get('phone_number');
        String apartmentType = leadFields.get('what_type_of_apartment_are_you_looking_to_buy?');

        if (String.isNotBlank(apartmentType)) {

            if (apartmentType.contains('1')) {
                newLead.No_of_Bedroom__c = '1';
            } 
            else if (apartmentType.contains('2')) {
                newLead.No_of_Bedroom__c = '2';
            } 
            else if (apartmentType.contains('3')) {
                newLead.No_of_Bedroom__c = '3';
            }
        }
        String phoneNumber = leadFields.get('phone_number');
        if (String.isNotBlank(phoneNumber)) {

        newLead.Phone = phoneNumber;

        if (phoneNumber.startsWith('+')) {
            Integer spaceIndex = phoneNumber.indexOf(' ');
            
            if (spaceIndex > 0) {
                newLead.Primary_Mobile_Code__c = phoneNumber.substring(0, spaceIndex);
                newLead.Primary_Mobile_Number__c = phoneNumber.substring(spaceIndex + 1);
            }
        } else {
            newLead.Primary_Mobile_Number__c = phoneNumber;
        }
}
        Database.insert(newLead, false); // Use partial success to avoid entire transaction failure if lead creation fails

		System.debug('Lead Created Successfully: ' + newLead.Id);
	}

	/**
	 * @description Handles Facebook webhook verification request.
	 *              Returns challenge value if verify token matches.
	 *
	 */

	@HttpGet
	global static void doGet() {
		RestRequest req = RestContext.request;
		RestResponse res = RestContext.response;

		String challenge = req.params.get('hub.challenge');
		String verifyToken = req.params.get('hub.verify_token');

		if (verifyToken == 'MY_SECRET_TOKEN') {
			res.statusCode = 200;
			res.responseBody = Blob.valueOf(challenge);
		} else {
			res.statusCode = 403;
			res.responseBody = Blob.valueOf('Verification Failed');
		}
	}
}