import { LightningElement } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import commitBrokerData from '@salesforce/apex/BrokerRegistrationFormController.commitBrokerData';
import commitOwnerData from '@salesforce/apex/BrokerRegistrationFormController.commitOwnerData';
import commitAgentData from '@salesforce/apex/BrokerRegistrationFormController.commitAgentData';
import commitProjectData from '@salesforce/apex/BrokerRegistrationFormController.commitProjectData';
import commitAttachmentData from '@salesforce/apex/BrokerRegistrationFormController.commitAttachmentData';
import IFA_STYLES from '@salesforce/resourceUrl/Ifa_Site';
import { loadStyle } from 'lightning/platformResourceLoader';
export default class BrokerRegistrationForm extends LightningElement {
    currentStep ='1'; showSpinner = false; newBrokerId; 
    isSuccessMsg = false;

    handleBrokerTypeFromChild(event){
        this.brokerageType = event.detail.value;
        console.log('Brokerage Type: '+this.brokerageType);
    }

    renderedCallback() {
        console.log('wait');
            if (this.stylesLoaded) return;
            this.stylesLoaded = true;

            loadStyle(this, IFA_STYLES)
                .then(() => console.log('CSS loaded'))
                .catch(error => console.error(error));
    }
    get fullWrapperClass() {

        return this.isSuccessMsg ? 'fullWrapper noBg' : 'fullWrapper';
    }
    goToStep(event){
        let childCompName = 'c-broker-registration-form-step'+this.currentStep;
        let isValid = this.template.querySelector(childCompName).validateField();
        console.log('!!ISValid: '+isValid);
        console.log('!!ISValid: '+childCompName);
        if(isValid=='True'){
            this.navigateToSteps(event.target.dataset.id);
        } else {
            this.showToast('Error!', isValid, 'error');
        }
    }


    goToPrevStep(event){
        this.navigateToSteps(event.target.dataset.id);

    }

    navigateToSteps(newStepNo){
        let crntStep = 'div.step'+this.currentStep;
        let newStep = 'div.step'+newStepNo;
        this.template.querySelector(crntStep).classList.add('slds-hide');
        this.template.querySelector(newStep).classList.remove('slds-hide');
        this.currentStep = newStepNo;

        // Scroll the newly shown step into view accounting for any fixed headers
        // Use requestAnimationFrame to ensure DOM is painted
        requestAnimationFrame(() => {
            const el = this.template.querySelector(newStep);
            if (el) {
                const rect = el.getBoundingClientRect();
                const absoluteTop = window.pageYOffset + rect.top;

                // Offset in pixels for any sticky header/path (increase to land higher)
                const headerOffset = 190;

                window.scrollTo({
                    top: Math.max(absoluteTop - headerOffset, 0),
                    behavior: 'smooth'
                });
            }
        });
    }

    onClickFinish(){
        this.showSpinner = true;
        let childCompName = 'c-broker-registration-form-step'+this.currentStep;
        let isValid = this.template.querySelector(childCompName).validateField();
        console.log('!!ISValid: '+childCompName);
        if(isValid=='True'){
            console.log('~~Final Step Validated');
            this.saveBrokerData();
        } else {
            this.showSpinner = false;
            this.showToast('Error!', isValid, 'error');
        }
    }

    saveBrokerData(){
        let brokerData = this.template.querySelector('c-broker-registration-form-step1').getFinalData();
        commitBrokerData({brokerData: brokerData}).then(data => {
            console.log('~~~NewBrokeId: '+data);
            this.newBrokerId = data;
            //this.saveProjectData();
            this.saveOwnerData();

        }).catch(error => {
            this.showSpinner = false;
            this.showToast('Error', error.body.message, 'error');
        });
    }

    saveProjectData(){
        let projectSelected = this.template.querySelector('c-broker-registration-form-step1').getProjectData();
        let projectObj = {Project_Name__c: projectSelected, Broker_Agency__c:this.newBrokerId};
        let projectData = [];
        projectData.push(projectObj);
        commitProjectData({projectData: projectData}).then(data => {
             this.saveOwnerData()
        }).catch(error => {
            this.showSpinner = false;
            this.showToast('Error', error.body.message, 'error');
        });
    }

    saveOwnerData(){
        let ownerData = this.template.querySelector('c-broker-registration-form-step2').getFinalData();
        ownerData = ownerData.map(obj=>({...obj, Broker_Agency__c:this.newBrokerId}));
        commitOwnerData({ownerData: ownerData}).then(data => {
            console.log('~~~NewOwnerData: '+data);
             this.saveAgentData();
        }).catch(error => {
            this.showSpinner = false;
            this.showToast('Error', error.body.message, 'error');
        });
    }
    
    saveAgentData(){
        let agentData = this.template.querySelector('c-broker-registration-form-step3').getFinalData();
        agentData = agentData.map(obj=>({...obj, Broker_Agency__c:this.newBrokerId}));
        commitAgentData({agentData: agentData}).then(data => {
            console.log('~~~NewAgentData: '+data);
            this.saveAttachmentData();
        }).catch(error => {
            this.showSpinner = false;
            this.showToast('Error', error.body.message, 'error');
        });
    }

    saveAttachmentData(){
        let attachmentData =  this.template.querySelector('c-broker-registration-form-step4').getFinalData();
        attachmentData = attachmentData.map(obj=>({...obj, brokerId: this.newBrokerId}));
        console.log('~~~AttachmentData: '+JSON.stringify(attachmentData));
        commitAttachmentData({attachmentData: attachmentData}).then(data => {
            console.log('~~~NewAttachment: '+data+'____'+this.newBrokerId);
            this.showSpinner = false;
            //this.showToast('Success', 'Registration successfull, please wait while we get back to you.', 'success');
            this.isSuccessMsg = true;
        }).catch(error => {
            this.showSpinner = false;
            this.showToast('Error', error.body.message, 'error');
        });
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