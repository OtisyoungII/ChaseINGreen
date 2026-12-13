# Android API endpoint preparation

The installed Android build still uses `https://chaseingreenpy.onrender.com`. The application reads its API origin from the Gradle property `CHASE_ANDROID_API_BASE_URL`; it is not fetched from a mutable remote setting. This keeps an unqualified AWS endpoint out of the working installation.

No approved permanent OES-owned AWS API origin is recorded in this Android branch. Do not substitute an `execute-api` URL, staging hostname, or a newly invented public name. The migration owner must supply the approved existing OES-owned hostname and verify its DNS, TLS certificate, API routes, Auth0 audience, customer compatibility, and rollback before a release candidate is built against it.

After that evidence exists, build in a separate release qualification pass with `-PCHASE_ANDROID_API_BASE_URL=https://<approved-existing-OES-API-host>`. Preserve `CHASE_ANDROID_AUTH0_AUDIENCE` and the existing Auth0 client/callback values unless the authentication owner explicitly approves a change. Compare authenticated `/me`, no-broker market endpoints, account-scoped Calendar, entitlement checks, and signed-out behavior against the current build. Do not install that build over the working Motorola installation until AWS production acceptance passes.

The signed AAB remains blocked on physical Android acceptance and AWS endpoint qualification. No DNS, Auth0, backend, or production configuration was changed by this preparation.
