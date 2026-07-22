import { LightningElement, wire, api, track } from 'lwc';
import getLatestFile from '@salesforce/apex/GetLatestFileRecord.getLatestFile';
import sendDocumentToCustomer from '@salesforce/apex/AddPropertyControllerClone.sendDocumentToCustomer';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { NavigationMixin } from 'lightning/navigation';
import { getRecord, getFieldValue } from 'lightning/uiRecordApi';
import PAYMENT_LINK_FIELD from '@salesforce/schema/Opportunity.Payment_Link__c';
import BOOKING_AMOUNT_PAID_FIELD from '@salesforce/schema/Opportunity.Is_Booking_Amount_Paid__c';


const FIELDS = [
    PAYMENT_LINK_FIELD,
    BOOKING_AMOUNT_PAID_FIELD
];
export default class GenrateDocumentPreview extends NavigationMixin(LightningElement) {
    @api recordId;
    @api documentName;
    @api fileId;
    @api attachmentId;
    @track vfPageURL;
    @track isPreviewAvailable = false;
    @track file;
    @track showSendToCustomerButton = false;
    showFrozenApprovalScreen = false;
    pollingAttempts = 0;
    maxAttempts = 5;
    isApproval = false;
    showApprovalMessage = false;
    isSuccessMsg = true;
    @track showPreviewModal = false;

    contentDocumentId;

    connectedCallback() {
        this.isSuccessMsg = false;
        setTimeout(() => {
            this.fetchLatestFile();
        }, 20000);

    }

    @wire(getRecord, { recordId: '$recordId', fields: FIELDS })
    opportunityRecord({ data, error }) {
        if (data) {
            const paymentLink = getFieldValue(data, PAYMENT_LINK_FIELD);
            const isBookingAmountPaid = getFieldValue(data, BOOKING_AMOUNT_PAID_FIELD);

            this.showSendToCustomerButton = (paymentLink && paymentLink.trim() !== '') || isBookingAmountPaid;
        }
    }




    fetchLatestFile() {
        getLatestFile({ recordId: this.recordId, documentName: this.documentName })
            .then(result => {

                this.isSuccessMsg = false;
                this.file = result.file;
                console.log(' this.file', JSON.stringify(this.file));
                this.isApproval = result.isReservationInApproval;

                if (this.isApproval) {
                    this.isPreviewAvailable = false;
                    this.showApprovalMessage = true;
                    return;
                }

                if (this.file?.ContentDocumentId && this.file.FileType === 'PDF') {

                    this.fileId = this.file.Id;
                    console.log('file id :', this.file.ContentDocumentId)
                    this.previewUrl = '/sfc/servlet.shepherd/version/download/' + this.fileId;

                    this.isPreviewAvailable = true;
                    if (this.showSendToCustomerButton == false) {
                        this.previewHandler();
                    }
                    this.showApprovalMessage = false;
                }
            })
            .catch(error => {
                console.error('Error fetching latest file:', error);
            });
    }

    previewHandler(event) {
        this[NavigationMixin.Navigate]({
            type: 'standard__namedPage',
            attributes: {
                pageName: 'filePreview'
            },
            state: {
                selectedRecordId: this.file.ContentDocumentId
            }
        });

    }

    handleSendToCustomer() {
        sendDocumentToCustomer({
            recordId: this.recordId,
            contentVersionId: this.file.Id
        })
            .then(() => {

                this.dispatchEvent(

                    new ShowToastEvent({

                        title: 'Success',
                        message: 'Document sent successfully.',
                        variant: 'success'
                    })
                );
            })
            .catch(error => {

                this.dispatchEvent(

                    new ShowToastEvent({

                        title: 'Error',
                        message: error.body.message,
                        variant: 'error'
                    })
                );
            });
    }
    openModal() {
        this.contentDocumentId =
            this.file.ContentDocumentId;
        this.showPreviewModal = true;
    }

    closeModal() {
        this.isPreviewAvailable = true;
        this.showSendToCustomerButton = false;
    }

}