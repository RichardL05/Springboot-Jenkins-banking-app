async function prepareLogin() {
    const message = document.getElementById('login-message');
    const parameters = new URLSearchParams(location.search);
    if (parameters.has('error')) message.textContent = 'The username or password is incorrect. Please try again.';
    if (parameters.has('logout')) message.textContent = 'You have signed out.';
    try {
        const response = await fetch('/csrf');
        if (!response.ok) throw new Error();
        const csrf = await response.json();
        document.getElementById('csrf').name = csrf.parameterName;
        document.getElementById('csrf').value = csrf.token;
        document.getElementById('login-submit').disabled = false;
    } catch {
        message.textContent = 'Unable to connect. Reload the page to try again.';
    }
}
prepareLogin();
