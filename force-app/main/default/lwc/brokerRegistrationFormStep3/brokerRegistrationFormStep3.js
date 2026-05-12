import { LightningElement, track, api } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';

export default class BrokerRegistrationFormStep3 extends LightningElement {
    @track agentDetails=[]; owner={}; editIndex;
    showModelPopup=false;
    _brokerageType;

    //@api brokerageType;  
    @api 
    set brokerageType(value) {
    this._brokerageType = value;
    console.log('BrokerageType: setter => ' + value);

    if (value === 'UAE Based Brokerage') {
        this.countryCode = '+971';

        this.owner = { 
            ...this.owner, 
            Mobile_Number__c: this.countryCode 
        };

        this.owner = JSON.parse(JSON.stringify(this.owner));
        console.log('Updated owner:', JSON.stringify(this.owner));
    } else {
        this.countryCode = '';
    }
}
 get brokerageType() {
        return this._brokerageType;
    }

    get isUaeBrokerage() {
        console.log('BrokerageType: :' + this.brokerageType);
        return this._brokerageType === 'UAE Based Brokerage';
    }

    get isInternationalBrokerage() {
        return this._brokerageType === 'International Brokerage';
    }
  

//Broker_Agent__c
  addAgents() {
    // Reset owner object
    this.owner = {};
 //   this.isUAEBroker = false;
     //   this.isInternationalBroker = false;
    // Reset edit index
    this.editIndex = null;

    // Broker type value empty
    this.owner.Broker_Type__c = '';

    // Show modal
    this.showModelPopup = true;
    //prepopulate +971 in UI
     if (this._brokerageType === 'UAE Based Brokerage') {
        this.owner.Mobile_Number__c = this.countryCode;
    }

    console.log(this.owner.Broker_Type__c, 'Broker Type on addAgents');
}

 handlePhoneKeyDown(event) {
        const input = event.target;
        const cursorPosition = input.selectionStart;
        if (this.countryCode && cursorPosition <= this.countryCode.length) {
            if (event.key === 'Backspace' || event.key === 'Delete') {
                event.preventDefault();
                setTimeout(() => {
                    input.setSelectionRange(this.countryCode.length, this.countryCode.length);
                }, 0);
            }
        }
    }

    //place the cursor after country code for UAE based brkerage
    handlePhoneFocus(event) {
        if (this.countryCode && this.record.Mobile_No__c === this.countryCode) {
            setTimeout(() => {
                event.target.setSelectionRange(this.countryCode.length, this.countryCode.length);
            }, 0);
        }
    } 

   /* @track isUAEBroker = false;
    @track isInternationalBroker = false;
    @track brokerTypeOptions = [
        { label: 'UAE Based Broker', value: 'UAE Based Broker' },
        { label: 'International Broker', value: 'International Broker' }
    ];
*/
   
connectedCallback() {
    //code
    console.log(this.owner.Broker_Type__c,'this.owner.Broker_Type__cthis.owner.Broker_Type__c')
}

/*handleBrokerTypeChange(event) {
    const value = event.detail.value ? event.detail.value.trim() : '';
    this.owner.Broker_Type__c = value;

    // Show correct field based on selection
    if (value === 'UAE Based Broker') {
        this.isUAEBroker = true;
         this.isInternationalBroker = false;
    } else if (value === 'International Broker') {
        this.isInternationalBroker = true;
         this.isUAEBroker = false;
    }
    
    // If value is empty or cleared, both flags remain false → conditional fields hidden
}*/

    // Show toast
    showToast(title, message, variant = 'info') {
        const event = new ShowToastEvent({
            title,
            message,
            variant,
            mode: 'dismissable'
        });
        this.dispatchEvent(event);
    }



    handleChange(event){
      
    let fieldName = event.target.name;
    let fieldValue = event.target.value;

    if (fieldName === 'Email__c') {
        this.validateEmail(fieldName, fieldValue, event);
    }
    else if (fieldName === 'Mobile_Number__c') {
         if (this.countryCode && !fieldValue.startsWith(this.countryCode)) {
                fieldValue = this.countryCode;
                event.target.value = this.countryCode;
            }

            this.owner = { 
                ...this.owner, 
                Mobile_Number__c: fieldValue 
            };

            this.owner = JSON.parse(JSON.stringify(this.owner));

            console.log('mobile after:', this.owner.Mobile_Number__c);

            this.validatePhone(fieldName, fieldValue, event);
        }
    
    else {
        this.owner[fieldName] = fieldValue; // update other fields normally
    }
    if (fieldName === 'Emirates_Id__c') {
            if (fieldValue.length > 18) {
                this.showToast('Error', 'Emirates ID cannot exceed 18 characters', 'error');
                event.target.value = fieldValue.substring(0, 18);
                fieldValue = fieldValue.substring(0, 18);
            }
        }
        this.owner[event.target.name] = event.target.value;
        console.log('~~'+JSON.stringify(this.owner));
    }

saveOwner() {
    // First validate all lightning-input fields
    let isValid = this.validateInputField();

    // Additional check: Broker Type must be selected
   /* if (!this.owner.Broker_Type__c || this.owner.Broker_Type__c.trim() === '') {
        isValid = false;

        // Show toast or inline error (optional)
       // this.showToast('Error', 'Please select a Broker Type', 'error');
    }*/

    // If UAE Based Broker, ensure Emirates ID is filled

    // Save if all validations pass

    if (isValid) {
        if (this._brokerageType === 'UAE Based Brokerage' 
            && this.owner.Mobile_Number__c === this.countryCode) {

            this.showToast('Error', 'Please enter the complete phone number', 'error');
            return;
        }
        if (this.editIndex != null) {
            this.agentDetails[this.editIndex] = this.owner;
        } else {
            this.agentDetails.push(this.owner);
        }
        this.showModelPopup = false;

      //reset owner fields
        this.owner = {};
      
    }
}


    validateInputField(){
        const allValid = [
            ...this.template.querySelectorAll('lightning-input'),
        ].reduce((validSoFar, inputCmp) => {
            inputCmp.reportValidity();
            return validSoFar && inputCmp.checkValidity();
        }, true);
        return allValid;
    }


validateEmail(fieldName, fieldValue, event) {
    // Simple email regex
    const emailRegex = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;

    if (!emailRegex.test(fieldValue)) {
        // Show validation message but do NOT clear value
        event.target.setCustomValidity('Invalid email format');
    } else {
        // Clear previous custom validity if valid
        event.target.setCustomValidity('');
        this.owner[fieldName] = fieldValue; // update record only if valid
    }

    // Show validation message on UI
    event.target.reportValidity();
}

validatePhone(fieldName, fieldValue, event) {
    const BrokerageType=this._brokerageType;
    console.log('broekr type',this._brokerageType)
    const digitsOnly = fieldValue.replace(/\D/g, '');
    const phoneRegex = /^[0-9+\-]+$/;
    if (!phoneRegex.test(fieldValue)) {
        event.target.setCustomValidity('Invalid Phone Number');
    }
    else if(BrokerageType=='International Brokerage'  &&  (fieldValue.length<5 || fieldValue.length>13)){
        console.log('Phone number cannot exceed 12 digits',+fieldValue.length);
        event.target.setCustomValidity('Invalid Phone Number,should be 5-13 digits');
    }
    else if(BrokerageType=='UAE Based Brokerage'  && (fieldValue.length<13  || fieldValue.length>13)){
        console.log('Phone number cannot exceed 9 digits',+fieldValue.length);
        event.target.setCustomValidity('Invalid Phone Number,should be 13 digits');
    }
     else {
        event.target.setCustomValidity('');
        this.owner[fieldName] = fieldValue; 
    }
    event.target.reportValidity();
}

    deletection(event){
        let tempAry = this.agentDetails;
        let deleteIndex = event.target.dataset.id;
        console.log('~~~~'+JSON.stringify(tempAry[deleteIndex]));
        tempAry.splice(deleteIndex, 1);
        this.agentDetails = tempAry;
    }

   editAction(event) {
    this.editIndex = event.target.dataset.id;
    this.owner = { ...this.agentDetails[event.target.dataset.id] }; // clone object to avoid binding issues
    this.showModelPopup = true;

    // Set flags based on existing data
    if (this.owner.Broker_Type__c === 'UAE Based Broker') {
        this.isUAEBroker = true;
        this.isInternationalBroker = false;
    } else if (this.owner.Broker_Type__c === 'International Broker') {
        this.isInternationalBroker = true;
        this.isUAEBroker = false;
    } else {
        this.isUAEBroker = false;
        this.isInternationalBroker = false;
    }
}

    hideModalBox(){
        this.showModelPopup=false;
          
    }

    @api validateField(){
        // Remove "Enter atleast one Agent Information" validation.
        // Keep per-record ID validation based on brokerage type.
        if (this._brokerageType === 'UAE Based Brokerage') {
            this.agentDetails.forEach(owner => {
                owner.International_ID_c__c = '';
            });
        }
        if (this._brokerageType === 'International Brokerage') {
            this.agentDetails.forEach(owner => {
                owner.Emirates_Id__c = '';
            });
        }

        for (let owner of this.agentDetails) {
            // Required ID based on brokerage type
            if (this._brokerageType === 'UAE Based Brokerage' && !owner.Emirates_Id__c) {
                return 'Emirates ID missing';
            } else if (this._brokerageType === 'International Brokerage' && !owner.International_ID_c__c) {
                return 'National ID missing';
            }
        }
        return 'True';
    }

    @api getFinalData(){
       return this.agentDetails; 
    }
}