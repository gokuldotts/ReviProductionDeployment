import { LightningElement, api, track } from 'lwc';
import getLatestFile from '@salesforce/apex/GetLatestFileRecord.getLatestFile';
import {NavigationMixin} from 'lightning/navigation'
export default class DocumentPreview extends NavigationMixin(LightningElement) {
    @api recordId;
    @api documentName;
    @api fileId;
    @api attachmentId;
    @track vfPageURL;
    @track isPreviewAvailable = false;
    @track file;
    pollingAttempts = 0;
    maxAttempts = 5;
    isApproval = false;
    showApprovalMessage = false;

    connectedCallback() {
        // Wait 10 seconds before starting
        setTimeout(() => {
            this.fetchLatestFile();
        }, 20000);
    }

    fetchLatestFile() {
    getLatestFile({ recordId: this.recordId, documentName: this.documentName })
        .then(result => {

            this.file = result.file;
            this.isApproval = result.isReservationInApproval;

            if (this.isApproval) {
                this.isPreviewAvailable = false;
                this.showApprovalMessage = true;
                return;
            }

            if (this.file?.Id) {
                this.fileId = this.file.ContentDocumentId;
                this.attachmentId = this.file.Id;
                this.previewHandler();
                this.isPreviewAvailable = true;
                this.showApprovalMessage = false;
            }
        })
        .catch(error => {
            console.error('Error fetching latest file:', error);
        });
    }

    previewHandler(event){
        this[NavigationMixin.Navigate]({ 
            type:'standard__namedPage',
            attributes:{ 
                pageName:'filePreview'
            },
            state:{ 
                selectedRecordId: this.fileId
            }
        })
    }
}