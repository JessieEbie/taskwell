# Connecting Claude (and Duet) to Taskwell

The connector lets an assistant find, add, edit, and complete your tasks. It cannot delete anything, change your lists, or see your Notes, settings, or calendar sign-ins.

Do these in order. Step 1 puts the limits in place before step 3 makes connecting possible.

## 1. Set the database limits

In Supabase, open **SQL Editor**, paste all of [`supabase/connector-setup.sql`](supabase/connector-setup.sql), and click **Run**. Supabase may warn that the script drops something. It only drops its own rules, so that it can be run twice.

The result lists every table with a `connector_limits` count. Expect 3 for `lists`, and 1 each for `allowed_emails`, `notes`, `tasks`, and `user_settings`. Any other table shows 0, which means a connector could use it as freely as you can.

If the project also runs the Scheduling poll app, run [`supabase/connector-scheduling-poll.sql`](supabase/connector-scheduling-poll.sql) next. It keeps connectors out of that app, then tests every limit. Expect `All connector limits are working`. The poll’s own tables still show 0 above, which is fine: they were already closed to direct access.

If your backend was set up before December 10, 2026, also run [`supabase/rollover.sql`](supabase/rollover.sql). The connector needs the column it adds.

## 2. Publish the connector and the app

From the project folder:

```bash
supabase functions deploy taskwell-mcp --no-verify-jwt --use-api --project-ref YOUR-PROJECT-ID
```

Then publish `index.html` as usual. It contains the "Allow access" screen.

## 3. Turn on sign-in for connectors

In Supabase, under **Authentication**:

1. **URL Configuration**: check that **Site URL** is the address of your Taskwell, such as `https://jessieebie.github.io/taskwell/`.
2. **OAuth Server**: turn it on, set **Authorization Path** to `/index.html`, turn on **dynamic client registration**, and save.

## 4. Add it to Claude

In Claude, open **Settings → Connectors → Add custom connector** and enter:

- Name: `Taskwell`
- URL: `https://YOUR-PROJECT-ID.supabase.co/functions/v1/taskwell-mcp`

Click **Connect**, sign in to Taskwell if asked, and check that the screen says it sends you back to `claude.ai` or `claude.com` before you allow it.

## Good to know

- **Calendar reminders.** The connector cannot reach Google Calendar. If it moves or completes a task that has a calendar reminder, it says so, and the reminder stays where it was until you change the task in Taskwell.
- **Turning it off.** Disconnect Taskwell in Claude's connector settings. To shut it off for everyone, turn off the OAuth Server and delete the `taskwell-mcp` function in Supabase.
- **"Taskwell could not finish that" every time.** Step 1 has not been run. The connector refuses to work without it.
