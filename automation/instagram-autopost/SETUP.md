# AquaNest → Instagram + WhatsApp Status autopost (n8n)

Every day at 10:00 IST this workflow takes the next unposted product from a Google Sheet, writes a caption with Groq, generates a product image with Hugging Face, hosts it on Cloudinary, publishes it to Instagram, and marks the row as posted.

```
Daily at 10:00 ─┐
Test run ───────┴─> Config → Read Products → Pick Product → Groq: Write Caption → Parse AI Output
  → Hugging Face: Generate Image → Cloudinary: Upload → Prepare Post → Instagram: Create Media
  → Wait 10s → Instagram: Check Status → Container Ready? → Is Ready ─ yes → Instagram: Publish → Mark Posted
                                                               └─ no → back to Wait 10s (max ~2 min)
  Mark Posted → WhatsApp Enabled? ─ yes → WhatsApp: Post Status ─ ok → Mark WhatsApp Posted
                                                                 └─ error → Mark WhatsApp Failed
```

| File | What it is |
|---|---|
| `workflow.json` | The workflow. Contains no secrets or account IDs; import it into n8n |
| `products.csv` | The 52 products from the app's seed catalogue, to import into the Google Sheet. `id` matches the Firestore doc id |
| `sanitize_export.py` | Cleans an n8n export before you commit or share it |

> **About the images:** the Hugging Face images are AI renders made from a text prompt, **not photos of the real products**. They show what the item looks like in general, not the exact model being sold. Use real product photos for anything where the exact look matters.

---

## 1. Accounts and keys

### Groq (captions)
1. Sign up at <https://console.groq.com>, then go to **API Keys → Create API key**. The key starts with `gsk_`.
2. Check that the model in **Config → groqModel** (`llama-3.3-70b-versatile`) is still listed at <https://console.groq.com/docs/models>. If it isn't, change it.

### Hugging Face (images)
1. Sign up at <https://huggingface.co>, go to **Settings → Access Tokens → Create new token** (fine-grained), and enable **"Make calls to Inference Providers"**. The token starts with `hf_`.
2. The default model is `black-forest-labs/FLUX.1-schnell`. Free accounts get a small monthly inference credit. If the model page doesn't offer the *HF Inference* provider, pick another text-to-image model that does and put it in **Config → hfModel**.

### Cloudinary (image hosting; Instagram needs a public image URL)
1. Sign up at <https://cloudinary.com>. Your **Cloud name** is on the dashboard.
2. Go to **Settings → Upload → Upload presets → Add upload preset** and set:
   - **Signing mode: Unsigned**
   - **Folder:** `aquanest/instagram`
   - optionally, allowed formats `png, jpg, webp` and a max file size.
3. Save, then note the **preset name**.
   *Unsigned* means no API secret is needed, but anyone who knows the preset name can upload into that folder. Treat the name as semi-private; the sanitizer replaces it in exports.

## 2. Instagram Professional account and Facebook Page
1. In the Instagram app: **Settings → Account type and tools → Switch to professional account** (Business works best).
2. Create a Facebook Page for AquaNest, or use an existing one.
3. Link them in Instagram (**Edit profile → Page → Connect**) or in Meta Business Suite. The Content Publishing API only works for professional accounts linked to a Page.

## 3. Meta app and long-lived token
1. Go to <https://developers.facebook.com/apps> → **Create app** → choose the **Business** type, or the Instagram/"Other" use case.
2. In the app, add the **Instagram** product and choose **API setup with Facebook login**.
3. Open **Graph API Explorer** (Tools menu) and select your app. Choose **User Token** and add these permissions:
   - `instagram_basic`
   - `instagram_content_publish`
   - `pages_show_list`
   - `pages_read_engagement`
   - `business_management`

   Click **Generate Access Token** and approve for your Page and Instagram account.
   The app can stay in **Development mode**: no App Review is needed while you only post to accounts owned by people with a role on the app.
4. Exchange the short-lived token (about 1 hour) for a **long-lived** one (about 60 days):
   ```
   https://graph.facebook.com/v23.0/oauth/access_token?grant_type=fb_exchange_token
     &client_id=APP_ID&client_secret=APP_SECRET&fb_exchange_token=SHORT_TOKEN
   ```
   Open that URL in a browser; the `access_token` in the response is your long-lived token. The app secret is under **App settings → Basic**. Never put it in the workflow.
5. Get your **Instagram business account ID**. In Graph API Explorer, run:
   ```
   me/accounts?fields=name,instagram_business_account
   ```
   Copy `instagram_business_account.id`; it goes in **Config → igUserId**.
6. The token expires after about 60 days. Set a reminder to repeat step 4, or create a non-expiring **System User** token in Meta Business Settings.

## 4. Google Sheet
1. Create a new Google Sheet, then **File → Import → Upload `products.csv`** and choose **Replace current sheet**.
2. Rename the tab to **`Products`**. Keep the header row exactly as it is: `id, name, category, description, retailPrice, posted, postedAt, igMediaId, postImageUrl`.
3. Copy the sheet ID from its URL (`https://docs.google.com/spreadsheets/d/<THIS_PART>/edit`) into **Config → googleSheetId**.
4. Products are posted from top to bottom. Reorder the rows to change what goes out first. Clear a row's `posted` cell to post it again.

## 5. Connect it all in n8n (http://localhost:5678)
The workflow **"AquaNest – Instagram Product Autopost"** is already imported, inactive. To import it somewhere else, use **Workflows → Import from file → `workflow.json`**.

1. **Config node:** fill in `googleSheetId`, `cloudinaryCloudName`, `cloudinaryUploadPreset` and `igUserId`. Bump `graphApiVersion` if Meta has retired `v23.0`.
2. **Credentials** (Overview → Credentials → Create). Use exactly these names and the nodes pick them up:

| Name | Type | Fields |
|---|---|---|
| `Groq API` | Header Auth | Name `Authorization`, Value `Bearer gsk_…` |
| `Hugging Face` | Header Auth | Name `Authorization`, Value `Bearer hf_…` |
| `Meta Graph Token` | Query Auth | Name `access_token`, Value *long-lived token* |
| `Google Sheets` | Google Sheets OAuth2 API | see below |

   For **Google Sheets OAuth2** on self-hosted n8n:
   1. In Google Cloud Console, create a project and enable the **Google Sheets API** and **Google Drive API**.
   2. Configure the OAuth consent screen and add yourself as a test user.
   3. Create an **OAuth client ID** of type *Web application*, with the redirect URI that n8n shows in the credential dialog (`http://localhost:5678/rest/oauth2-credential/callback`).
   4. Paste the client ID and secret into n8n and click **Sign in with Google**.
3. Open each node with a credential warning and select the credential.

## 5b. WhatsApp Status (WAHA), optional

After Instagram publishes, the same image and caption (hashtags removed) is
posted to your WhatsApp Status through [WAHA](https://waha.devlike.pro), a
self-hosted WhatsApp HTTP API.

> **Ban risk.** WAHA drives WhatsApp Web unofficially. WhatsApp can restrict
> or ban the number. **Use a spare number, not your business line.** One
> status a day is low-risk, but there is no guarantee.

1. Run WAHA next to n8n on a shared Docker network, so n8n can reach it at
   `http://waha:3000`. The port is bound to localhost only: WAHA's docs say
   never to expose it publicly.
   ```bash
   docker network create aquanest            # once
   docker network connect aquanest n8n
   docker run -d --name waha --restart unless-stopped --network aquanest \
     -p 127.0.0.1:3000:3000 \
     -e WAHA_API_KEY=choose-a-long-random-key \
     -e WAHA_DASHBOARD_USERNAME=admin -e WAHA_DASHBOARD_PASSWORD=choose-a-password \
     -v waha-sessions:/app/.sessions \
     devlikeapro/waha
   ```
   (Check WAHA's install docs for the current session-storage path if
   sessions don't survive a restart.)
2. Open http://localhost:3000/dashboard, start the **default** session and
   scan the QR code with the spare phone (WhatsApp → Linked devices).
   Wait until the session shows **WORKING**.
3. In n8n, create a **Header Auth** credential named **WAHA API**: name
   `X-Api-Key`, value = the `WAHA_API_KEY` you chose. Select it on
   **WhatsApp: Post Status**.
4. In **Config**: `wahaUrl` (default `http://waha:3000`), `wahaSession`
   (default `default`). Set `whatsappEnabled` to `false` to skip WhatsApp.
5. Add two columns to the sheet: `waStatus` and `waPostedAt` (already in
   `products.csv`). Each run writes `posted` or `failed: <reason>` there.
   A WhatsApp failure never fails the run, because the Instagram post is
   already live.

Notes
- The status goes to all your contacts (or the audience set in WhatsApp's
  Status privacy settings).
- The caption drops hashtag words, so a `#` inside a sentence (e.g. "#1")
  is removed too.

## 6. Test, then activate
1. **Dry run without posting:** right-click **Instagram: Publish → Deactivate** (this also skips WhatsApp, which runs after it), then click **Test run → Execute workflow**. Check:
   - the caption in *Parse AI Output*;
   - the image in Cloudinary (open *Prepare Post → igImageUrl*);
   - that *Instagram: Check Status* reaches `FINISHED`.

   Nothing is published, and the sheet isn't marked.
2. **Real run:** reactivate **Instagram: Publish** and execute again. The post goes **live** on Instagram, and the first unposted row gets `posted = TRUE`, `postedAt`, `igMediaId` and `postImageUrl`.
3. Turn the workflow **Active** using the toggle in the top bar. It then runs daily at 10:00 Asia/Kolkata, which is set in the workflow settings and matches `GENERIC_TIMEZONE`. When every row is posted, runs stop quietly at *Pick Product*.

**If something fails**
- **Groq or Hugging Face 401:** the credential value must include `Bearer `.
- **Hugging Face 503 or timeout:** the model is cold or out of credit. The node retries 3 times; otherwise pick another model.
- **Instagram error `(#10)` or `(#200)`:** a permission is missing from the token, or the account isn't linked to the Page.
- **Instagram "Only photo or video can be accepted":** Instagram can't fetch the image. Open the `igImageUrl` in a private window to check it's public.

## 7. Export without secrets
Credential secrets never appear in an n8n export; they stay encrypted in n8n's database. Exports do include account-specific data: your sheet, Cloudinary and Instagram IDs, credential IDs, instance metadata, and any pinned test data. Clean every export before committing:

```bash
# from the n8n container (or use Download in the n8n editor)
docker exec n8n n8n export:workflow --id=<WORKFLOW_ID> --output=/tmp/wf.json
docker cp n8n:/tmp/wf.json ./export.json && docker exec n8n rm /tmp/wf.json

python3 sanitize_export.py export.json workflow.json   # refuses to write if it spots a key or token
rm export.json
```
