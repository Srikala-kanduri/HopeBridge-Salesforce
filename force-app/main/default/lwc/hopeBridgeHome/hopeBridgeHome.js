
import { LightningElement } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';
import heroImage from '@salesforce/resourceUrl/HopeBridgeHeroPhoto';

export default class HopeBridgeHome extends NavigationMixin(LightningElement) {

    heroImageUrl = heroImage;

    handleBrowseNeeds() {
        this.navigateToPage('Login');
    }

    handleInstitutionRegister() {
    this[NavigationMixin.Navigate]({
        type: 'standard__webPage',
        attributes: {
            url: './SelfRegister'
        }
    });
}

handleRegister() {
    this[NavigationMixin.Navigate]({
        type: 'standard__webPage',
        attributes: {
            url: './SelfRegister'
        }
    });
}

    navigateToPage(pageName) {
        this[NavigationMixin.Navigate]({
            type: 'comm__namedPage',
            attributes: {
                name: pageName
            }
        });
    }
}
