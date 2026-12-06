import { LightningElement } from 'lwc';

export default class HopeBridgeHeader extends LightningElement {
    handleLogin() {
        window.location.assign('./login');
    }

    handleRegister() {
        window.location.assign('./SelfRegister');
    }
}