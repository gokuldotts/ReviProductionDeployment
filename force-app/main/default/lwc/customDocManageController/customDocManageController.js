import { LightningElement, api, track, wire } from 'lwc';
import { getRecord } from 'lightning/uiRecordApi';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import getApplicableDocument from '@salesforce/apex/CustomDocManageController.getDocMetaDataInfo';
import addFilesonRecord from '@salesforce/apex/CustomDocManageController.addFilesonRecord';
import getDocumentRecordList from '@salesforce/apex/CustomDocManageController.getDocumentList';
import deleteUploadedFile from '@salesforce/apex/CustomDocManageController.deleteFile'
import { NavigationMixin } from 'lightning/navigation';
import { loadStyle, loadScript } from 'lightning/platformResourceLoader';
import fileUploadCustomCss from '@salesforce/resourceUrl/fileUploadCustomCss';
import LightningConfirm from 'lightning/confirm';
import userId from '@salesforce/user/Id';
import PROFILE_NAME_FIELD from '@salesforce/schema/User.Profile.Name';
const USER_FIELDS = [PROFILE_NAME_FIELD];


export default class CustomDocManagement extends NavigationMixin(LightningElement) {
    @api recordId;
    @track documentType;
    @track isLoading = false;
    @track record;
    @track fileData;
    @track sObjectLookupApiname;
    @track docRecords = [];
    @track callOnce = true;
    profileName;
    showDocRecModal;
    cameraCaptureRef;
    documentRecords = [];

    // for preview files in single pdf
    isLibLoaded = false;
    pdfLibInstance;

    @track columns = [
        {
            label: "DOCUMENT TYPE",
            fieldName: "docName",
            type: "url",
            //fixedWidth: 150,
            hideDefaultActions: "true",
            typeAttributes: {
                label: {
                    fieldName: "Name",
                },
                target: "_blank",
            },
            cellAttributes: {
                iconName: 'standard:file', iconPosition: 'left'
            }
        },
        {
            label: "UPLOAD",
            type: "button",
            //fixedWidth: 120,
            typeAttributes: {
                label: "Upload",
                name: "Upload",
                title: "Upload",
                disabled: {
                    fieldName: "disableUploadButton",
                },
                value: "Upload",
                iconPosition: "left",
                variant: "base",
                iconName: 'utility:upload' //utility:attach
            },
        },
        {
            label: "VIEW",
            type: "button",
            //fixedWidth: 120,
            hideDefaultActions: "true",
            typeAttributes: {
                name: "View",
                disabled: {
                    fieldName: "disableViewButton",
                },
                label: "View",
                name: "View",
                title: "View",
                value: "View",
                iconPosition: "left",
                variant: "base",
                iconName: 'utility:preview'
            },
        },
        {
            label: "EDIT",
            type: "button",
            //fixedWidth: 120,
            hideDefaultActions: "true",
            typeAttributes: {
                name: "Edit",
                disabled: {
                    fieldName: "disableEditButton",
                },
                label: "Edit/Replace",
                name: "Edit",
                title: "Edit",
                value: "Edit",
                iconPosition: "left",
                variant: "base",
                iconName: 'action:upload'
            },
        },
        {
            label: "DOWNLOAD",
            type: "button",
            //fixedWidth: 120,
            typeAttributes: {
                label: "Download",
                name: "Download",
                title: "Download",
                disabled: {
                    fieldName: "disableDownloadButton",
                },
                value: "Download",
                iconPosition: "left",
                variant: "base",
                iconName: 'utility:download' //utility:attach
            },
        },
    ];



    renderedCallback() {
        console.log('renderedCallback---96->', this.callOnce);
        if (this.callOnce)
            this.fetchMetaDoc();

        Promise.all([
            loadStyle(this, fileUploadCustomCss)
        ]).then(() => {
            console.log('Files loaded');
        })
            .catch(error => {
                console.log(error.body.message);
            });

    }

    @wire(getRecord, { recordId: userId, fields: USER_FIELDS })
    wiredUser({ error, data }) {
        if (data) {
            this.profileName = data.fields.Profile.displayValue || data.fields.Profile.value;
        } else if (error) {
            console.error('Error fetching user record:', error);
        }
    }

    fetchMetaDoc() {
        console.log('---142->');
        getApplicableDocument({ recordId: this.recordId })
            .then(result => {
                this.documentRecords = result;
                console.log('result---145->', result);
                this.documentType = result?.map(
                    ({ Id, MasterLabel }) => ({ value: MasterLabel, label: MasterLabel })
                );

                result.forEach(item => {
                    console.log('each result---145->', item);
                    this.sObjectLookupApiname = item.Sobject__c;

                });
                let obj = new Object();
                obj.sobjectType = 'Document__c';

                obj[this.sObjectLookupApiname] = this.recordId;
                obj.Document_Name__c = '';
                this.record = obj;
                this.getDocumentRecord();
                this.callOnce = false;
            }).catch(error => {
                this.error = error;

            })
    }

    getDocumentRecord() {
        try {
            getDocumentRecordList({ recordId: this.recordId, sObjectLookupApiname: this.sObjectLookupApiname })
                .then(result => {
                    this.docRecords = result.map(item => {
                        const hasFile = item.Content_Document_Id__c ? true : false;

                        return {
                            "Id": item.Id,
                            "docName": "/" + item.Id,
                            "Name": item.Document_Name__c,
                            "url": hasFile ? `/sfc/servlet.shepherd/document/download/${item.Content_Document_Id__c}` : null,
                            "contentDocId": item.Content_Document_Id__c,
                            "disableUploadButton": hasFile,   // disable upload if file exists
                            "disableViewButton": !hasFile,    // disable view if no file
                            "disableEditButton": !hasFile,    // disable edit if no file
                            "disableDownloadButton": !hasFile // disable download if no file
                        };
                    });
                }).catch(error => {
                    this.error = error;
                    this.docRecords = undefined;
                })
        } catch (e) {
            console.log(e.message)
        }
    }
    callRowAction(event) {
        const actionName = event.detail.action.name;
        const row = event.detail.row;

        switch (actionName) {
            case 'Upload':
                this.openfileUpload(row);  // pass row info
                break;
            case 'View':
                this.handlePreview(row);
                break;
            case 'Edit':
                this.handleReplaceFile(row);
                break;
            case 'Download':
                this.handleDownloadRow(row);
                break;
            default:
                break;
        }
    }
    handlePreview(row) {
        console.log('row.Name', row.Name);
        if (!row.contentDocId) {
            this.showToast('Error', 'No document uploaded for preview', 'error');
            return;
        }
        const selectedRecord = this.documentRecords.find(doc => doc.MasterLabel === row.Name);
        console.log('selectedRecord -->', selectedRecord.View_Access__c);
        console.log('profileName -->', this.profileName);
        if (selectedRecord.View_Access__c != null && selectedRecord.View_Access__c != this.profileName) {
            this.dispatchEvent(
                new ShowToastEvent({
                    title: 'Error',
                    message: 'You have not access to preview this Document!',
                    variant: 'error'
                })
            );
        }
        else {
            this[NavigationMixin.Navigate]({
                type: 'standard__namedPage',
                attributes: {
                    pageName: 'filePreview'
                },
                state: {
                    selectedRecordId: row.contentDocId   // Salesforce ContentDocument Id
                }
            });
        }
    }

    handleDownloadRow(row) {
        console.log("Download file", row.contentDocId);
        const downloadUrl = `/sfc/servlet.shepherd/document/download/${row.contentDocId}`;
        const link = document.createElement('a');
        link.href = downloadUrl;
        link.download = '';
        document.body.appendChild(link);
        link.click();
        document.body.removeChild(link);
    }

    async handleReplaceFile(row) {
        console.log('name---.', row.Name);
        console.log('documentId-->' + row.Id);
        const result = await LightningConfirm.open({
            message: 'Are you sure you want to Replace this file.',
            variant: 'header',
            label: 'Replace file',
            theme: 'warning',
        });
        if (result) {
            console.log('event-->')
            this.isLoading = true;
            deleteUploadedFile({ documentId: row.Id })
                .then(result => {
                    this.isLoading = false;
                    this.openfileUpload(row);
                })
        }
    }

    openfileUpload(row) {
        this.record.Id = row.Id;
        this.record.Document_Name__c = row.Name;

        // open file selector dynamically
        let input = document.createElement("input");
        input.type = "file";
        input.accept = ".pdf,.png,.jpg,.doc,.docx";
        input.onchange = e => {
            const file = e.target.files[0];
            if (!file) return;

            let reader = new FileReader();
            reader.onload = () => {
                let base64 = reader.result.split(",")[1];
                this.fileData = {
                    filename: file.name,
                    base64: base64,
                    recordId: this.record.Id
                };
                this.handleFileSubmit();
            };
            reader.readAsDataURL(file);
        };
        input.click();
    }

    handleFileSubmit() {
        const { base64, filename, recordId } = this.fileData
        this.isLoading = true;
        console.log('base64 - ', base64);
        addFilesonRecord({ base64: base64, filename: filename, documentObj: this.record })
            .then(result => {
                this.fileData = null
                this.isLoading = false;
                this.dispatchEvent(
                    new ShowToastEvent({
                        title: 'Success',
                        message: 'File uploaded successfully!!',
                        variant: 'success'
                    })
                );
                this.getDocumentRecord();

            }).catch(error => {
                console.log('error - ', error);
                if (error?.body?.pageErrors?.length) {
                    error.body.pageErrors.forEach(err => {
                        console.log('Page Error:', err.message);
                        this.error = err.message;
                    });
                }
                this.error = error;
                this.dispatchEvent(
                    new ShowToastEvent({
                        title: 'error',
                        message: this.error,
                        variant: 'error'
                    })
                );
            })
    }

    showRecordEditForm(event) {
        this.showDocRecModal = true;
    }
    closeDocRecModal(event) {
        this.showDocRecModal = false;
    }
    handleDocRecSuccess(event) {
        let recId = event.detail.id;
        console.log(recId);
        this.showDocRecModal = false;
        this.toast('Document record has been created.')
        try {
            this.getDocumentRecord();
        } catch (e) {
            console.log(e.message)
        }

    }
}