import { LightningElement, api, track } from 'lwc';
import { CONST_DATA } from 'c/brokerRegistrationConstants';
import getConDocId from '@salesforce/apex/BrokerRegistrationFormController.getContentDocId';

export default class BrokerRegistrationFormStep4 extends LightningElement {
    //@track uploadFiles=[]; 
    brokerContDoc=[];
    @api brokerageType;

    get acceptedFormats() {
       return ['.pdf', '.png', '.jpg', '.jpeg'];
    }
    
    fullUploadFiles = CONST_DATA['uploadFiles'];

   /*connectedCallback() {
        let file = JSON.parse(JSON.stringify(CONST_DATA['uploadFiles']));
        
        this.uploadFiles = file;
    }*/

    get uploadFiles() {
        if (!this.brokerageType) 
            this.brokerageType = 'UAE Based Brokerage'; // Default to UAE if not set

      return this.fullUploadFiles.filter(file =>
        this.brokerageType === 'UAE Based Brokerage'
            ? file.forUAE
            : file.forINT
        );

    }
   
   handleUploadFinished(event) {
        let index = event.target.dataset.index;
        console.log('~~~~index'+index);
        let fileName = event.detail.files[0].name;
        console.log('~~~~fileName'+fileName);
        let contVersionId = event.detail.files[0].contentVersionId;   
        console.log('~~~~contVersionId'+contVersionId);
        let tempFiles = this.uploadFiles;
           console.log('~~~~tempFiles'+JSON.stringify(tempFiles));
        getConDocId({contVersionId:contVersionId}).then(res =>{
            console.log('~~~~res'+res);
            console.log('~~~~index'+tempFiles[index]);
            tempFiles[index].fileName = fileName;
                console.log('~~~~filename'+tempFiles[index].fileName);
            tempFiles[index].contentDocId = res;
                console.log('~~~~contentdocid'+tempFiles[index].contentDocId);
            tempFiles[index].isFileUploaded = true;
                console.log('~~~~fileuploaded'+tempFiles[index].isFileUploaded );
            this.fullUploadFiles  = [...tempFiles];
            console.log('Updated uploadFiles:', JSON.stringify(this.fullUploadFiles ));
        })
        .catch(error => {
            console.error('Error in getConDocId:', error);
        });
    }



   removeUploadedImage(event){
        let index = event.target.dataset.index;
        let tempFiles = this.uploadFiles;
        let contDocIdToDelete = tempFiles[index].contentDocId;
        tempFiles[index].fileName = '';
        tempFiles[index].contentDocId = '';
        tempFiles[index].isFileUploaded = false;
        this.fullUploadFiles  = [...tempFiles];
       // this.uploadFiles = tempFiles;
    }

    @api validateField(){
        let allValid=true;
        this.uploadFiles.forEach(currentItem => {
            if(currentItem.required && !currentItem.isFileUploaded){
                allValid = false;
                return false;
            }
        });
        console.log('~~Valid: '+allValid);
        let returnVal;
        if(allValid){
            returnVal = 'True';
        } else {
            returnVal = 'Please Upload all Mandatory documents';
        }
        return returnVal;
    }

    @api getFinalData(){
        let attachmentList = [];

            this.uploadFiles.forEach(item => {
            if (item.isFileUploaded && item.contentDocId) {
                attachmentList.push({
                    label: item.label,
                    contentDocId: item.contentDocId,
                    isFileUploaded: item.isFileUploaded
                });
            }
        });

        return attachmentList;
    }
}