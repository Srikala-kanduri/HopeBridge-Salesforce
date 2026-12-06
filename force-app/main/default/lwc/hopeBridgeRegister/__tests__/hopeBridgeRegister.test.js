import { createElement } from '@lwc/engine-dom';
import HopeBridgeRegister from 'c/hopeBridgeRegister';

describe('c-hope-bridge-register', () => {
    afterEach(() => {
        // The jsdom instance is shared across test cases in a single file so reset the DOM
        while (document.body.firstChild) {
            document.body.removeChild(document.body.firstChild);
        }
    });

    it('shows and hides the password field independently', () => {
        const element = createElement('c-hope-bridge-register', {
            is: HopeBridgeRegister
        });

        document.body.appendChild(element);

        element.selectedRole = 'Donor';
        element.step = 'form';

        return Promise.resolve().then(() => {
            const passwordInput = element.shadowRoot.querySelector('[data-id="password"]');
            const toggle = element.shadowRoot.querySelectorAll('lightning-button-icon')[0];

            toggle.click();

            return Promise.resolve();
        }).then(() => {
            const passwordInput = element.shadowRoot.querySelector('[data-id="password"]');
            expect(passwordInput.type).toBe('text');

            const toggle = element.shadowRoot.querySelectorAll('lightning-button-icon')[0];
            toggle.click();

            return Promise.resolve();
        }).then(() => {
            const passwordInput = element.shadowRoot.querySelector('[data-id="password"]');
            expect(passwordInput.type).toBe('password');
        });
    });

    it('shows and hides confirm password independently', () => {
        const element = createElement('c-hope-bridge-register', {
            is: HopeBridgeRegister
        });

        document.body.appendChild(element);

        element.selectedRole = 'Donor';
        element.step = 'form';

        return Promise.resolve().then(() => {
            const toggles = element.shadowRoot.querySelectorAll('lightning-button-icon');
            toggles[1].click();

            return Promise.resolve();
        }).then(() => {
            const confirmInput = element.shadowRoot.querySelector('[data-id="confirmPassword"]');
            expect(confirmInput.type).toBe('text');
        });
    });
});