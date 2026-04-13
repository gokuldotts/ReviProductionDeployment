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

    connectedCallback() {
        // Wait 10 seconds before starting
        setTimeout(() => {
            this.fetchLatestFile();
        }, 20000);
    }

    fetchLatestFile() {
        getLatestFile({ recordId: this.recordId,documentName:this.documentName})
            .then(result => {
                this.file = result;
                if (this.file?.Id) {
                    this.fileId = this.file.ContentDocumentId;
                    this.attachmentId = this.file.Id;
                    this.previewHandler();
                    this.isPreviewAvailable = true;
                    //this.vfPageURL = `${window.location.origin}/sfc/servlet.shepherd/version/renditionDownload?rendition=THUMB720BY480&versionId=${this.fileId}`;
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