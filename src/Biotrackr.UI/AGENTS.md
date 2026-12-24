# Biotrackr.UI

* `BiotrackrApiService` returns null or an empty page when a call fails, so a page showing no data may be hiding an error. Check the logs before changing the page.
* In a bUnit test for a page with a chart or gauge, call `JSInterop.SetupRadzenChartInterop()`. Loose mode alone fails with a null reference inside Radzen.
* The sign-in check is off in Development, so running the site locally proves nothing about it. Test sign-in changes with `bash scripts/verify.sh --contract Biotrackr.UI`.
* `/healthz` returns 200 even when the APIs behind it are down. Read `status` in the body.
