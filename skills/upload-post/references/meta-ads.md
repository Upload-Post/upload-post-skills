# Meta Ads: promote a Facebook or Instagram post

Advertise a post that is already published, from the user's own Meta ad account. Meta bills the ad spend to that account; Upload-Post never charges it. Full reference: https://docs.upload-post.com/api/meta-ads

## Rules to know first

- **Everything is created paused.** Nothing spends until the campaign, the ad set and the ad are all active. Resuming, or sending `"status": "active"`, spends the user's money: ask first, with the budget, the dates and the targeting in front of them.
- **Money is in whole units** of the ad account's currency, not cents: `10` is 10.00, `25.5` is 25.50. Currencies such as JPY take no decimals.
- **Without an end a boost starts now and runs until it is paused.** Send `schedule.end_date` unless the user wants that. A lifetime budget always needs an end.
- **Ads that reach the EU must say who they promote and who pays**: `dsa_beneficiary` and `dsa_payor`. Ask the user. They can be left out only if the ad account has both saved (`dsa_defaults` in `GET /account`); otherwise the answer is `400 dsa_information_required`.
- **Ads about jobs, housing, credit, financial products, politics or gambling** need `special_ad_categories`. Ask when it is not clear. The first four allow no gender and only ages 18-65.
- **It has its own sign-in.** Connecting or disconnecting Meta Ads never touches the Facebook and Instagram connection used to publish.
- **Archiving is not pausing.** Meta does not let an archived campaign, ad set or ad run again.
- **Never repeat a write that answered `502 write_outcome_unknown`.** Meta may have applied it: list the campaigns first.

## With the API

Base: `https://api.upload-post.com/api/uploadposts/ads/meta`, header `Authorization: Apikey YOUR_KEY`. With several ad accounts connected, add `X-Ads-Account-Id: act_123`, or `?profile_username=` for the account linked to a profile.

```bash
M=https://api.upload-post.com/api/uploadposts/ads/meta
AUTH='Authorization: Apikey YOUR_KEY'

# 1. Is an ad account connected? An empty list = none: POST $M/connect returns authorize_url for the user to open
curl "$M/accounts" -H "$AUTH"

# 2. Find the post: the Page, then the posts Meta lets you promote (use boost_post_id)
curl "$M/pages" -H "$AUTH"
curl "$M/pages/123456789/posts?eligible_only=true" -H "$AUTH"
#    Instagram: the feed posts and reels of the account linked to that Page
curl "$M/pages/123456789/posts?platform=instagram&eligible_only=true" -H "$AUTH"

# 3. Optional: ids of the interests to target
curl -G "$M/targeting/interests" -H "$AUTH" --data-urlencode 'q=cooking'

# 4. Create the boost, paused: 10.00 a day, from 1 to 8 February 2027.
#    With "dry_run": true it checks everything and creates nothing.
curl -X POST "$M/boost" -H "$AUTH" -H 'Content-Type: application/json' -d '{
  "platform": "facebook",
  "post_id": "123456789_987654321",
  "budget": {"amount": 10, "type": "daily"},
  "schedule": {"start_date": "2027-02-01", "end_date": "2027-02-08"},
  "targeting": {"countries": ["ES"], "age_min": 25, "age_max": 55},
  "dsa_beneficiary": "Example SL",
  "dsa_payor": "Example SL",
  "idempotency_key": "launch-boost-1"
}'
# {"success": true, "campaign_id": "601", "adset_id": "701", "creative_id": "801", "ad_id": "901", "status": "PAUSED", ...}

# 5. After the user says yes: turn it on (this starts spending)
curl -X POST "$M/campaigns/601/resume" -H "$AUTH"
curl -X POST "$M/adsets/701/resume" -H "$AUTH"
curl -X POST "$M/ads/901/resume" -H "$AUTH"

# 6. Results, and who saw it
curl "$M/insights?object_id=601&date_preset=last_7d" -H "$AUTH"
curl "$M/insights?object_id=601&breakdown=age_gender" -H "$AUTH"

# Stop spending
curl -X POST "$M/campaigns/601/pause" -H "$AUTH"
```

- **An Instagram post**: `"platform": "instagram"`, `post_id` is its `boost_post_id` from `GET /pages/<page_id>/posts?platform=instagram` (the media id) and `page_id`, required, that same Page. `instagram_user_id`, also in that answer, is optional. `400 instagram_not_linked` means the Page has no Instagram professional account linked; `403 meta_permission_denied`, that the connection has no Instagram permission: connect Meta Ads again and keep it.
- `goal` is `engagement` by default; also `traffic`, `awareness` and `video_views`. `traffic` needs, on Facebook, a post that links to a website and, on Instagram, `link_url`, with an optional `call_to_action` (`LEARN_MORE` by default). Both fields are only for Instagram: a Facebook post keeps its own link.
- `schedule` dates are days in the ad account's time zone; `start_time` and `end_time` take ISO 8601 instead. A daily budget has to run at least 24 hours.
- `targeting`: `countries` (required, up to 25), `age_min` and `age_max` (13-65), `gender` `all|male|female`, `interests` `[{"id": "...", "name": "..."}]` (up to 50), `publisher_platforms` (`facebook`, `instagram`, `audience_network`, `messenger`; Meta chooses without it) and `advantage_audience`: `true` lets Meta go beyond the audience (then `age_min` is 18-25 and `age_max` 65).
- If Meta refuses a step of a boost, the campaign already made is deleted. `details.rolled_back: false` means it was not: `details.created` lists what exists.

## Campaigns from scratch

`POST /campaigns` (`name`, `objective`) → `POST /adsets` (`campaign_id`, `name`, `optimization_goal`, `targeting`, and `budget` unless the campaign has one) → `POST /creatives` (one of `facebook_post_id`, `instagram_media_id` or `link_ad`) → `POST /ads` (`adset_id`, `creative_id`, `name`). Each one is created paused.

- `link_ad` is a new ad that is not on the Page: `{"page_id", "link", "message", "name", "description", "image_url", "call_to_action"}`, the first two required; `name` is the headline.
- `PATCH /campaigns/<id>` changes `name`, `budget` and `spend_cap`; `PATCH /adsets/<id>`, `name`, `budget`, `end_date` and the `dsa_*` fields; `PATCH /ads/<id>`, only `name`. A budget keeps its type, daily or lifetime, and changes at most 4 times an hour (`429 budget_change_limit`).
- `DELETE /campaigns/<id>`, `/adsets/<id>` and `/ads/<id>` cannot be undone and need `?confirm=true`. Ask first.
- Lists (`GET /campaigns`, `/adsets`, `/ads`) also show what was made in Meta Ads Manager. Filter with `effective_status=ACTIVE,PAUSED`; the next page is `after=<next_cursor>`. In them, the amounts in whole units are the fields that end in `_amount`.

## With the MCP server

The same steps with the tools `meta_ads_read` and `manage_meta_ads`:

1. `meta_ads_read` `{"action": "accounts"}`. With none connected, `manage_meta_ads` `{"action": "connect"}` returns the `authorize_url` the user opens.
2. `meta_ads_read` `{"action": "pages"}`, then `{"action": "page_posts", "page_id": "123456789", "params": {"eligible_only": true}}`. For an Instagram post add `"platform": "instagram"` to those `params`.
3. `manage_meta_ads` `{"action": "boost", "params": {"platform": "facebook", "post_id": "123456789_987654321", "budget": {"amount": 10, "type": "daily"}, "schedule": {"start_date": "2027-02-01", "end_date": "2027-02-08"}, "targeting": {"countries": ["ES"]}, "dsa_beneficiary": "Example SL", "dsa_payor": "Example SL"}}`. For an Instagram post, `"platform": "instagram"` and also `"page_id": "123456789"`.
4. After the user approves: `{"action": "resume_campaign", "campaign_id": "601"}`, `{"action": "resume_adset", "adset_id": "701"}` and `{"action": "resume_ad", "ad_id": "901"}`. Outside ChatGPT the first call returns a preview; repeat it with `"confirmed": true` once they agree.
5. `meta_ads_read` `{"action": "insights", "params": {"object_id": "601", "breakdown": "age_gender"}}`.
