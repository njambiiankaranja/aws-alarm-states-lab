# aws-alarm-states-lab

A small AWS lab, built with Terraform, that shows what a CloudWatch alarm does in three situations: when things are healthy, when something is wrong, and when the data simply stops arriving.

The third case is the one people miss. A sender that has crashed looks the same as a system that is quiet, because in both cases nothing arrives. Whether the alarm treats that silence as healthy, unknown or a problem depends on one setting, and this lab measures the difference.

Every result below comes from a real run. All times are UTC.

## How it works

```
heartbeat script (my terminal) --+
                                 +--> CloudWatch metrics --> alarm checks its rule every minute
EC2 test server (CPU, status) ---+                                     |
                                                                       v
                                               state changes: OK / ALARM / INSUFFICIENT_DATA
                                                                       |
                                                                       v
                                                         SNS topic --> email to me
```

1. Metrics arrive in CloudWatch, either from the EC2 server or from a heartbeat number that I publish myself with `aws cloudwatch put-metric-data`.
2. Each alarm checks its rule about once a minute.
3. When the state changes, the alarm sends a message to an SNS topic.
4. SNS emails the message to me.

## Background: the three states and the missing data setting

| State | Meaning |
|---|---|
| OK | The alarm rule is false: things look healthy |
| ALARM | The alarm rule is true: something is wrong, as the rule defines it |
| INSUFFICIENT_DATA | CloudWatch cannot tell, because data is missing. New alarms start here |

Terms used below:

- **Datapoint:** one reading for one period. With a 60 second period and the Minimum statistic, a datapoint is the lowest value seen in that minute.
- **Evaluation periods and datapoints to alarm:** "2 of 3" means 2 of the last 3 periods must breach the threshold before the alarm goes into ALARM.
- **Missing data setting (`treat_missing_data`):** what the alarm does when a period has no datapoint.

| Setting | How a period with no data is counted |
|---|---|
| `missing` | Not counted. If every period is empty, the alarm goes to INSUFFICIENT_DATA |
| `notBreaching` | As healthy, so the alarm stays OK |
| `breaching` | As a failure, so the alarm goes to ALARM |
| `ignore` | The alarm keeps its current state |

## What it builds

Ten resources in `us-east-1`:

| Resource | Purpose |
|---|---|
| EC2 instance (t3.micro, Amazon Linux 2023, nginx) | A test server that reports CPU and status check metrics |
| Security group | HTTP in, everything out. No SSH |
| IAM role, policy attachment and instance profile | Lets the server be reached through Session Manager |
| SNS topic and email subscription | Delivers alarm emails |
| Three CloudWatch alarms | Described below |

## The three alarms

| Alarm | Metric | Rule | Why it is here |
|---|---|---|---|
| `cpu-high` | `AWS/EC2` `CPUUtilization`, Average | Above 70 for 2 of the last 3 one-minute periods | Shows the difference between evaluation periods and datapoints to alarm |
| `status-check-failed` | `AWS/EC2` `StatusCheckFailed`, Maximum | Above 0 for 2 of 2 periods | A stopped instance stops reporting this metric |
| `heartbeat` | `AlarmStatesLab` `Heartbeat` (custom), Minimum | Below 1 for 2 of 2 periods | Lets me cause each state on purpose, without a server |

All three send a message to the same SNS topic for ALARM, OK and INSUFFICIENT_DATA. How each alarm treats missing data comes from one variable, `missing_data_behavior`.

## Design decisions

- **Detailed monitoring is on.** The alarms use a 60 second period, and basic EC2 monitoring only publishes every 5 minutes, which would leave most periods empty.
- **A heartbeat metric I publish myself.** Publishing `1` keeps the alarm OK, `0` breaches it, and stopping the script makes the data go missing. Each state is easy to trigger exactly.
- **One variable controls missing data.** `missing_data_behavior` accepts `missing`, `notBreaching`, `breaching` or `ignore`, so the same silence can be tested under each setting.
- **No SSH.** The server is reached through Session Manager, so port 22 is closed. Metadata service version 2 is required and the disk is encrypted.
- **Each alarm description says what to check first**, so the alert email carries a first step.

## Results

### New alarms start in INSUFFICIENT_DATA

All three alarms were created at about 10:10 and began in INSUFFICIENT_DATA, because they had no readings yet.

| Alarm | Reached OK | Time after creation |
|---|---|---|
| `cpu-high` | 10:12:07 | about 2 minutes |
| `status-check-failed` | 10:17:49 | about 7 minutes (a new instance takes a few minutes to report its first status check) |
| `heartbeat` | 10:21:32 | 53 seconds after the first heartbeat was published (10:20:39) |

### Experiment 1: unhealthy heartbeat

I started publishing `Heartbeat=0` at 10:24:49. The alarm changed from OK to ALARM at 10:26:32, **1 minute 43 seconds** later. The ALARM email gave the reason: two datapoints of `0.0` (the 10:24 and 10:25 minutes) were below the threshold of 1.

### Experiment 2: recovery

I started publishing `Heartbeat=1` again at 10:30:48. The alarm changed from ALARM to OK at 10:32:32, **1 minute 44 seconds** later. The alarm spent exactly 6 minutes in ALARM.

### Experiment 3: the heartbeat goes silent with `missing_data_behavior = "missing"`

<<PENDING-EXP3: last heartbeat 10:34:55, script stopped 10:35:13. Add the state change, its time and the gap from the last heartbeat.>>

### Experiment 4: the same silence with `missing_data_behavior = "breaching"`

<<PENDING-EXP4: add the change made, the new state, its time and how it differs from experiment 3.>>

### What the results show

- A single healthy datapoint is enough for an alarm to go OK, but going into ALARM needs every period in the window to breach. That is why the first OK came in 53 seconds while raising the alarm took 1 minute 43 seconds.
- Detection and recovery took almost the same time (1 minute 43 seconds and 1 minute 44 seconds).
- Both heartbeat state changes landed exactly on the `:32` second of a minute, which suggests the alarm is evaluated once a minute at a fixed second.
- The email is sent once per change of state, not repeatedly while the alarm stays in ALARM.

### Raw alarm history

The output of `scripts/alarm-history.sh`. The offset `+03:00` is my local time, so subtract 3 hours to get UTC.

```
<<PENDING-HISTORY: replace this block with the final output of ./scripts/alarm-history.sh after experiment 4 (it will include experiments 1 to 4).>>
```

## Something that went wrong

The first attempt to publish the heartbeat from a second terminal failed with `InvalidClientTokenId`. The AWS login in that terminal was not the one used for Terraform, because the credentials were set in the first terminal only. My first version of the script also printed "published" when the call had failed, which hid the problem.

The script now checks the login before it starts and prints `FAILED` when a publish fails. The credentials used here are temporary and expire, so a long test can fail for that reason alone.

## Run it

Requires Terraform 1.5 or later and AWS credentials for an account you control.

```bash
cp terraform.tfvars.example terraform.tfvars   # then put your email in it
terraform init
terraform plan
terraform apply
```

Click the confirmation link in the AWS email, or no alerts will arrive. `terraform.tfvars` is ignored by git.

## Run the experiments

Run each command in a terminal that has working AWS credentials.

```bash
# healthy heartbeat, in the background
./scripts/heartbeat.sh 1 > ~/heartbeat.log 2>&1 &

# unhealthy heartbeat
pkill -f heartbeat.sh
./scripts/heartbeat.sh 0 > ~/heartbeat.log 2>&1 &

# silence
pkill -f heartbeat.sh

# state changes with timestamps for all three alarms
./scripts/alarm-history.sh
```

`alarm-history.sh` prints your local time offset, while the console and the emails use UTC.

To change how missing data is treated, edit `missing_data_behavior` in `terraform.tfvars` and run `terraform apply`.

## Teardown

```bash
pkill -f heartbeat.sh
terraform destroy
```

<<PENDING-DESTROY: after the destroy, add one sentence: terraform state list was empty and no instance, alarms or topic with the alarm-states-lab prefix remained.>>

## Files

| File | Contents |
|---|---|
| `providers.tf` | Terraform and provider versions, region, default tags |
| `variables.tf` | Region, name prefix, alert email, missing data setting, instance type, CPU threshold |
| `main.tf` | Security group and the instance |
| `iam.tf` | Role for Session Manager |
| `monitoring.tf` | SNS topic, subscription and the three alarms |
| `outputs.tf` | Instance ID, public IP, alarm names |
| `scripts/heartbeat.sh` | Publishes the heartbeat metric |
| `scripts/alarm-history.sh` | Prints alarm state changes |

## What this project does not do

- **The CPU and status check alarms were only observed going to OK.** I did not drive them into ALARM with a CPU load test or by stopping the instance.
- **Each experiment was run once.** The times are single measurements, not averages.
- **The heartbeat is sent from my own terminal**, with temporary administrator credentials. It is a lab stand-in, not a production sender.
- **Notifications go to one email address.** There is no on-call routing and no chat integration.
- **Memory and disk are not monitored.** That needs the CloudWatch agent, which is not installed.
- **State is stored locally** and is not committed.
- **There is a single instance** with no load balancer or failover.

## Possible next steps

- Run the CPU load test and stop the instance, and record those alarms going to ALARM.
- Install the CloudWatch agent and alarm on memory and disk.
- Add a metric filter on a log pattern and alarm on it.
- Write a short runbook for each alarm.
- Move state to an S3 backend.