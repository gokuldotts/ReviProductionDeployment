import { LightningElement, track, api } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';


export default class BrokerRegistrationFormStep2 extends LightningElement {
    @track ownerDetails=[]; @track owner={}; editIndex;
    showModelPopup=false;
    _brokerageType;

   // @api brokerageType;  
    
   @api 
    set brokerageType(value) {
    this._brokerageType = value;
    console.log('BrokerageType: setter => ' + value);

    if (value === 'UAE Based Brokerage') {
        this.countryCode = '+971';

        this.owner = { 
            ...this.owner, 
            Mobile_No__c: this.countryCode 
        };

        this.owner = JSON.parse(JSON.stringify(this.owner));
        console.log('Updated owner:', JSON.stringify(this.owner));
    } else {
        this.countryCode = '';
    }
}

  /*  @api 
    set brokerageType(value) {
        this._brokerageType = value;
        console.log('BrokerageType: setter' + this._brokerageType);
        
        if (this._brokerageType && this._brokerageType === 'UAE Based Brokerage') {
            this.countryCode = '+971';
            this.owner.Mobile_No__c=this.countryCode;
        
            console.log(JSON.stringify(this.owner));
            console.log('this.owner.Mobile_No__c', this.owner.Mobile_No__c);
        } else {
            this.countryCode = '';
        }
    }*/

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

    addOwner(){
        this.owner={}; this.editIndex=null;
        this.showModelPopup=true;
        //display +971 in UI
        if (this._brokerageType === 'UAE Based Brokerage') {
        this.owner.Mobile_No__c = this.countryCode;
    }
    }

     //populate country code and non editable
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
    
handleChange(event) {
    let fieldName = event.target.name;
    let fieldValue = event.target.value;
    
    console.log('~~~~fieldName ' + fieldName);
    
    if (fieldName === 'POA__c') {
        
        console.log('!!!POA: ',this.owner[event.target.name]);

        const activeItems = this.ownerDetails.filter(item => item.POA__c);
        console.log('!!!activeItems: ' + JSON.stringify(activeItems));
        console.log('~activeItems.length: ' + activeItems.length);

        console.log('!!!owner: ' , JSON.stringify(this.ownerDetails));
        if (activeItems.length == 1 && event.target.checked==true) {
            this.showToast('Error', 'Already POA is checked', 'error');
            this.owner[event.target.name] = false;
        }
        else{
            this.owner[event.target.name] = event.target.checked;
        }
        
    }
    else if (fieldName === 'Email__c') {
          this.owner[event.target.name] = fieldValue;
        this.validateEmail(fieldName, fieldValue, event);
    } 
  /*  else if (fieldName === 'Mobile_No__c') {
        console.log('mobile::', fieldValue);
        
        if (this.countryCode && !fieldValue.startsWith(this.countryCode)) {
            this.owner.Mobile_No__c = this.countryCode;
            event.target.value = this.countryCode;
        } else {
            this.owner.Mobile_No__c = fieldValue;
        }
        this.validatePhone(fieldName, fieldValue, event);
    } */
    else if (fieldName === 'Mobile_No__c') {
          this.owner[event.target.name] = fieldValue;
            console.log('mobile before:', fieldValue);

            if (this.countryCode && !fieldValue.startsWith(this.countryCode)) {
                fieldValue = this.countryCode;
                event.target.value = this.countryCode;
            }

            this.owner = { 
                ...this.owner, 
                Mobile_No__c: fieldValue 
            };

            this.owner = JSON.parse(JSON.stringify(this.owner));

            console.log('mobile after:', this.owner.Mobile_No__c);

            this.validatePhone(fieldName, fieldValue, event);
        }
   
    
        // Passport number validation (max 9 chars)
    else if (fieldName === 'Passport_Number__c') {

           if (fieldValue.length > 9) {
                this.showToast('Error', 'Passport Number cannot exceed 9 characters', 'error');
                event.target.value = fieldValue.substring(0, 9);
                fieldValue = fieldValue.substring(0, 9);
            }
            this.owner[event.target.name] = fieldValue;
        }

        // Emirates ID validation (max 18 chars)
     else if (fieldName === 'Emirates_Id__c') {
          
            if (fieldValue.length > 18) {
                this.showToast('Error', 'Emirates ID cannot exceed 18 characters', 'error');
                event.target.value = fieldValue.substring(0, 18);
                fieldValue = fieldValue.substring(0, 18);
            }
            this.owner[event.target.name] = fieldValue;
        }
        else {
            this.owner[event.target.name] = fieldValue;
            if (fieldName === 'Emirates_Id_Expiry_Date__c') {
            this.validateDate(fieldName, fieldValue, event);
        }
        }
        return isValid;
}

validateDate(fieldName, fieldValue, event) {
    let todayDate = new Date();
    todayDate.setHours(0, 0, 0, 0);

    let selectedDate = new Date(fieldValue);
    selectedDate.setHours(0, 0, 0, 0);

    if (selectedDate < todayDate) {
        this.showToast('Error', 'Previous Date is not allowed', 'error');

        // Clear both UI and record
        this.owner[fieldName] = '';
        event.target.value = '';
    } else {
        this.owner[fieldName] = fieldValue;
    }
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
   // console.log('broekr type',this._brokerageType)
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

    validatePOA(){
        
    }

    saveOwner(){
        let isValid = this.validateInputField();
        console.log('~~owner',JSON.stringify(this.owner));
         console.log('~~onsaveowner',JSON.stringify(this.ownerDetails));
        if(isValid){
           if (this._brokerageType === 'UAE Based Brokerage' 
                     && this.owner.Mobile_No__c === this.countryCode) {

            this.showToast('Error', 'Please enter the complete phone number', 'error');
            return; 
        }
            if(this.editIndex!=null){
                this.ownerDetails[this.editIndex] = this.owner;
            } else {
                this.ownerDetails.push(this.owner);
            }
            this.showModelPopup=false;
        }
    }

  

    deletection(event){
        let tempAry = this.ownerDetails;
        let deleteIndex = event.target.dataset.id;
        console.log('~~~~'+JSON.stringify(tempAry[deleteIndex]));
        tempAry.splice(deleteIndex, 1);
        this.ownerDetails = tempAry;
    }

    editAction(event){
        this.editIndex = event.target.dataset.id;
        this.owner = this.ownerDetails[event.target.dataset.id];
        this.showModelPopup=true;
    }

    hideModalBox(){
        this.showModelPopup=false;
    }

    validateInputField(){
        const allValid = [
            ...this.template.querySelectorAll('.ownerInput lightning-input'),
        ].reduce((validSoFar, inputCmp) => {
            inputCmp.reportValidity();
            return validSoFar && inputCmp.checkValidity();
        }, true);
        return allValid;
    }

    @api validateField(){

        let returnVal = 'True';
        if(this.ownerDetails.length==0){
            return 'Enter atleast one Owner Information';
        }

       const activeItems = this.ownerDetails.filter(item => item.POA__c);
            if(activeItems.length==0){
                return  'POA should be checked for atlease one owner.';
        }

        if (this._brokerageType === 'UAE Based Brokerage') {
        this.ownerDetails.forEach(owner => {
            owner.National_Id__c = ''; 
        });
        }
        if (this._brokerageType === 'International Brokerage') {
        this.ownerDetails.forEach(owner => {
            owner.Emirates_Id__c = '';
            owner.Emirates_Id_Expiry_Date__c='';
        });
        }
            console.log('ownerdetails::',JSON.stringify(this.ownerDetails));
            
            for (let owner of this.ownerDetails) {
            if (this._brokerageType === 'UAE Based Brokerage' && (!owner.Emirates_Id__c || !owner.Emirates_Id_Expiry_Date__c)) {
                return 'Emirates ID missing/Expiry Date missing';
            } 
            else if (this._brokerageType === 'International Brokerage' && !owner.National_Id__c) {
               return 'National Id missing';
            }
            }           
        
        return returnVal;
       
    }

    @api getFinalData(){
       return this.ownerDetails; 
    }

    showToast(title, message, variant){
        const event = new ShowToastEvent({
            title: title,
            message: message,
            variant: variant,
            mode: 'dismissable'
        });
        this.dispatchEvent(event);
    }
}