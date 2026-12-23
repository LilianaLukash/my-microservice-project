# Lesson 10. Адміністрування баз даних — гнучкий Terraform-модуль для RDS і Aurora

Домашнє завдання курсу **GoIT DevOps CI/CD**, тема 10: створення універсального Terraform-модуля `modules/rds`, який розгортає або класичний Amazon RDS, або кластер Amazon Aurora через прапорець `use_aurora`.

Модуль додано до наявного проєкту з Lesson 8–9 (VPC, ECR, EKS, Jenkins, Argo CD, Helm chart Django). База даних створюється в приватних підмережах VPC і доступна лише з CIDR VPC.

## Модуль `modules/rds`

```
modules/rds/
├── rds.tf         # aws_db_instance + aws_db_parameter_group (use_aurora = false)
├── aurora.tf      # aws_rds_cluster + aws_rds_cluster_instance + aws_rds_cluster_parameter_group (use_aurora = true)
├── shared.tf      # aws_db_subnet_group + aws_security_group (обидва режими)
├── variables.tf   # типізовані змінні з описами, defaults і validation
└── outputs.tf     # уніфіковані outputs для RDS і Aurora
```

Поведінка:

- `use_aurora = false` — створюються `aws_db_parameter_group` і `aws_db_instance`.
- `use_aurora = true` — створюються `aws_rds_cluster_parameter_group`, `aws_rds_cluster` і `aws_rds_cluster_instance` (`aurora_instance_count`, за замовчуванням 1 writer; `>= 2` додає readers).
- В обох режимах створюються спільні `aws_db_subnet_group` (приватні підмережі) і `aws_security_group`.
- Порт `local.effective_port`: `5432` для PostgreSQL / Aurora PostgreSQL і `3306` для MySQL / Aurora MySQL, якщо `port = null`.
- Якщо для Aurora передати базове ім’я движка, модуль мапить `postgres` → `aurora-postgresql` і `mysql` → `aurora-mysql`.
- Сховище завжди шифрується (`storage_encrypted = true`), публічний доступ вимкнено (`publicly_accessible = false`).

### Приклад: RDS PostgreSQL (`use_aurora = false`)

```hcl
module "rds" {
  source = "./modules/rds"

  identifier          = "lesson-db"
  use_aurora          = false
  engine              = "postgres"
  engine_version      = "16.4"
  instance_class      = "db.t3.medium"
  multi_az            = false
  allocated_storage   = 20
  storage_type        = "gp3"
  db_name             = "appdb"
  username            = "dbadmin"
  password            = var.db_password
  vpc_id              = module.vpc.vpc_id
  subnet_ids          = module.vpc.private_subnet_ids
  allowed_cidr_blocks = [var.vpc_cidr_block]

  db_parameters = [
    {
      name         = "max_connections"
      value        = "200"
      apply_method = "pending-reboot"
    },
    {
      name         = "log_statement"
      value        = "ddl"
      apply_method = "immediate"
    },
    {
      name         = "work_mem"
      value        = "4096"
      apply_method = "immediate"
    }
  ]
}
```

### Приклад: Aurora PostgreSQL Cluster (`use_aurora = true`)

```hcl
module "rds" {
  source = "./modules/rds"

  identifier            = "lesson-db"
  use_aurora            = true
  engine                = "postgres" # автоматично стане aurora-postgresql
  engine_version        = "16.4"
  instance_class        = "db.t3.medium"
  aurora_instance_count = 2 # writer + 1 reader
  db_name               = "appdb"
  username              = "dbadmin"
  password              = var.db_password
  vpc_id                = module.vpc.vpc_id
  subnet_ids            = module.vpc.private_subnet_ids
  allowed_cidr_blocks   = [var.vpc_cidr_block]

  db_parameters = [
    {
      name         = "max_connections"
      value        = "200"
      apply_method = "pending-reboot"
    },
    {
      name         = "log_statement"
      value        = "all"
      apply_method = "immediate"
    },
    {
      name         = "work_mem"
      value        = "4096"
      apply_method = "immediate"
    }
  ]
}
```

Можна також явно вказати `engine = "aurora-postgresql"` або `engine = "aurora-mysql"`.

### Змінні `modules/rds`

| Name | Type | Description | Default |
| --- | --- | --- | --- |
| `identifier` | `string` | Унікальний ідентифікатор RDS instance або Aurora cluster | `"lesson-db"` |
| `use_aurora` | `bool` | `true` — Aurora cluster; `false` — standalone RDS instance | `false` |
| `engine` | `string` | `postgres`, `mysql`, `aurora-postgresql`, `aurora-mysql`. Для Aurora базові імена мапляться автоматично | `"postgres"` |
| `engine_version` | `string` | Версія движка | `"16.4"` |
| `instance_class` | `string` | Клас інстанса RDS або Aurora | `"db.t3.medium"` |
| `multi_az` | `bool` | Multi-AZ для standalone RDS (ігнорується в Aurora) | `false` |
| `allocated_storage` | `number` | Розмір сховища в GiB для standalone RDS | `20` |
| `storage_type` | `string` | Тип сховища RDS: `gp2`, `gp3`, `io1`, `io2`, `standard` | `"gp3"` |
| `db_name` | `string` | Ім’я початкової бази даних | `"appdb"` |
| `username` | `string` | Master username | `"dbadmin"` |
| `password` | `string` (sensitive) | Master password | `"ChangeMe_DB_Pass123"` |
| `port` | `number` | Порт БД. `null` → `5432` (PostgreSQL) або `3306` (MySQL) | `null` |
| `vpc_id` | `string` | VPC, у якому створюється security group | required |
| `subnet_ids` | `list(string)` | Приватні підмережі для DB subnet group (мінімум 2 AZ) | required |
| `allowed_cidr_blocks` | `list(string)` | CIDR-блоки з доступом до порту БД | `[]` |
| `allowed_security_group_ids` | `list(string)` | Додаткові security group з доступом до порту БД | `[]` |
| `parameter_group_family` | `string` | Явне сімейство parameter group. `null` → визначається з engine/version | `null` |
| `db_parameters` | `list(object)` | Параметри БД (`name`, `value`, `apply_method`) | `max_connections=200` (`pending-reboot`), `log_statement=ddl`, `work_mem=4096` |
| `aurora_instance_count` | `number` | Кількість Aurora instances (`1` writer, `>= 2` readers) | `1` |
| `backup_retention_period` | `number` | Термін зберігання автоматичних бекапів у днях | `7` |
| `skip_final_snapshot` | `bool` | Пропустити фінальний snapshot під час destroy | `true` |
| `deletion_protection` | `bool` | Захист від видалення | `false` |
| `apply_immediately` | `bool` | Застосовувати зміни одразу | `true` |
| `tags` | `map(string)` | Додаткові теги ресурсів | `{}` |

### Як змінити тип бази даних

Усі параметри задаються кореневими змінними в `variables.tf` або через `-var` / `terraform.tfvars`.

**RDS ↔ Aurora**

```bash
# Standalone RDS PostgreSQL (типовий режим цього репозиторію)
terraform plan -var="use_aurora=false" -var="db_engine=postgres" -var="db_engine_version=16.4"

# Aurora PostgreSQL cluster з writer і reader
terraform plan -var="use_aurora=true" -var="db_engine=postgres" -var="db_engine_version=16.4" -var="aurora_instance_count=2"
```

**PostgreSQL ↔ MySQL**

```bash
# RDS MySQL
terraform plan -var="use_aurora=false" -var="db_engine=mysql" -var="db_engine_version=8.0.39"

# Aurora MySQL
terraform plan -var="use_aurora=true" -var="db_engine=mysql" -var="db_engine_version=8.0.mysql_aurora.3.08.0"
```

Для MySQL замініть `db_parameters` на параметри сімейства MySQL: `log_statement` і `work_mem` є параметрами PostgreSQL.

**Версія движка, клас інстанса, Multi-AZ**

```bash
terraform plan \
  -var="db_engine_version=16.4" \
  -var="db_instance_class=db.t3.medium" \
  -var="db_multi_az=true"
```

`db_multi_az` діє лише для standalone RDS. Aurora забезпечує високу доступність через `aurora_instance_count >= 2` (writer + readers у різних AZ subnet group).

**Параметри `db_parameters`**

Сімейство parameter group визначається автоматично:

| Engine | Version example | Family |
| --- | --- | --- |
| `postgres` | `16.4` | `postgres16` |
| `mysql` | `8.0.39` | `mysql8.0` |
| `aurora-postgresql` | `16.4` | `aurora-postgresql16` |
| `aurora-mysql` | `8.0.mysql_aurora.3.08.0` | `aurora-mysql8.0` |

`max_connections` у PostgreSQL є статичним параметром, тому для нього потрібен `apply_method = "pending-reboot"`. `log_statement` може бути `"all"` або `"ddl"`. `work_mem` задається в кілобайтах (`"4096"` = 4 MiB).

### Outputs модуля

Уніфіковані outputs працюють в обох режимах: `endpoint`, `reader_endpoint`, `port`, `mode`, `db_subnet_group_name`, `security_group_id`, `parameter_group_name`, `arn`, `id`.

У корені вони експортуються як `rds_endpoint`, `rds_reader_endpoint`, `rds_port`, `rds_mode` тощо.

## Структура проєкту

Файли домашнього завдання розташовані в корені гілки `lesson-db-module`:

```
.
├── main.tf
├── backend.tf
├── outputs.tf
├── variables.tf
├── Jenkinsfile
├── README.md
├── .gitignore
├── Dockerfile
├── entrypoint.sh
├── requirements.txt
├── manage.py
├── config/
├── core/
├── modules/
│   ├── s3-backend/
│   │   ├── s3.tf
│   │   ├── dynamodb.tf
│   │   ├── variables.tf
│   │   └── outputs.tf
│   ├── vpc/
│   │   ├── vpc.tf
│   │   ├── routes.tf
│   │   ├── variables.tf
│   │   └── outputs.tf
│   ├── rds/
│   │   ├── rds.tf
│   │   ├── aurora.tf
│   │   ├── shared.tf
│   │   ├── variables.tf
│   │   └── outputs.tf
│   ├── ecr/
│   │   ├── ecr.tf
│   │   ├── variables.tf
│   │   └── outputs.tf
│   ├── eks/
│   │   ├── eks.tf
│   │   ├── aws_ebs_csi_driver.tf
│   │   ├── variables.tf
│   │   └── outputs.tf
│   ├── jenkins/
│   │   ├── jenkins.tf
│   │   ├── variables.tf
│   │   ├── providers.tf
│   │   ├── values.yaml
│   │   └── outputs.tf
│   └── argo_cd/
│       ├── argo_cd.tf
│       ├── variables.tf
│       ├── providers.tf
│       ├── values.yaml
│       ├── outputs.tf
│       └── charts/
│           ├── Chart.yaml
│           ├── values.yaml
│           └── templates/
│               ├── application.yaml
│               └── repository.yaml
└── charts/
    └── django-app/
        ├── Chart.yaml
        ├── values.yaml
        └── templates/
            ├── deployment.yaml
            ├── service.yaml
            ├── configmap.yaml
            └── hpa.yaml
```

Кореневі файли Terraform:

- `main.tf` — AWS, Kubernetes і Helm providers. Підключаються модулі `s3_backend`, `vpc`, `rds`, `ecr`, `eks`, `jenkins` і `argo_cd`. `module.rds` отримує `module.vpc.vpc_id`, `module.vpc.private_subnet_ids` і `allowed_cidr_blocks = [var.vpc_cidr_block]`.
- `backend.tf` — remote backend: S3 `liliana-lukash-terraform-state-lesson-8-9`, ключ `lesson-db-module/terraform.tfstate`, DynamoDB `terraform-locks`, `encrypt = true`.
- `outputs.tf` — S3, DynamoDB, VPC, RDS/Aurora, ECR URL, EKS, Jenkins і Argo CD.
- `variables.tf` — параметри VPC і бази даних (`use_aurora`, `db_engine`, `db_engine_version`, `db_instance_class`, `db_multi_az`, `db_parameters` тощо), облікові дані Jenkins і URL GitHub-репозиторію.

## Решта інфраструктури (Lesson 8–9)

Проєкт також створює AWS-інфраструктуру в регіоні `us-west-2` і розгортає Django-застосунок в Amazon EKS за допомогою Jenkins (CI) та Argo CD (CD):

- віддалене зберігання Terraform state в S3 і блокування через DynamoDB;
- VPC з публічними та приватними підмережами, Internet Gateway, NAT Gateway і тегами Kubernetes для `LoadBalancer`;
- ECR-репозиторій для Docker-образів;
- кластер EKS з managed node group, OIDC provider і аддоном `aws-ebs-csi-driver` (IRSA);
- Jenkins у кластері (Helm) з Kaniko/Git агентами та pipeline job;
- Argo CD у кластері (Helm) з автоматичною синхронізацією Helm chart `django-app`.

### Архітектура CI/CD

```mermaid
flowchart LR
  Dev[Developer] -->|git push| GitHub[GitHub repository]
  GitHub -->|SCM poll / manual build| Jenkins[Jenkins on EKS]
  Jenkins -->|Kaniko build and push| ECR[Amazon ECR]
  Jenkins -->|Git commit image.tag| GitHub
  GitHub -->|watch charts/django-app| ArgoCD[Argo CD]
  ArgoCD -->|Helm sync| EKS[EKS namespace django-app]
  ECR -->|pull image| EKS
```

### `modules/s3-backend`

S3-бакет `liliana-lukash-terraform-state-lesson-8-9` з versioning, шифруванням AES256 і блокуванням публічного доступу; DynamoDB-таблиця `terraform-locks`.

### `modules/vpc`

Мережа `lesson-8-9-vpc` (`10.0.0.0/16`) з трьома публічними і трьома приватними підмережами, IGW, NAT Gateway і тегами Kubernetes для LoadBalancer. Приватні підмережі використовуються модулем RDS.

### `modules/ecr`

Репозиторій `lesson-8-9-ecr` зі скануванням образів під час push.

### `modules/eks`

Кластер `lesson-8-9-eks` і node group `lesson-8-9-nodes`. Файл `aws_ebs_csi_driver.tf` створює OIDC provider, IAM-роль для IRSA і EKS addon `aws-ebs-csi-driver`.

### `modules/jenkins`

Namespace `jenkins`, StorageClass `gp3`, Helm release Jenkins, Service `LoadBalancer`, pipeline job `django-app-ci`.

### `modules/argo_cd`

Namespace `argocd`, Helm release `argo-cd` і локальний chart, який реєструє Git-репозиторій і Argo CD `Application` `django-app`.

## Helm chart `charts/django-app`

Chart з Lesson 7, адаптований для GitOps: Deployment, Service `LoadBalancer` (`80` → `8000`), ConfigMap і HPA. Для повної готовності подів PostgreSQL має бути доступний за значеннями ConfigMap (`POSTGRES_HOST`). Endpoint бази можна взяти з `terraform output -raw rds_endpoint`.

## Перший запуск і S3 backend (bootstrap)

Бакет і таблиця блокувань створюються цим самим Terraform-проєктом, але `backend.tf` уже вказує на S3. Під час першого запуску цих ресурсів ще немає.

1. Для перевірки конфігурації без remote state:

```bash
terraform init -backend=false
terraform validate
```

2. Створіть бакет і DynamoDB разом з іншою інфраструктурою. Тимчасово приберіть або перейменуйте `backend.tf`, виконайте `terraform init` і `terraform apply`.
3. Поверніть `backend.tf` і перенесіть state у S3:

```bash
terraform init -migrate-state
```

**Увага щодо S3 state bucket:** `backend.tf` зберігає state у бакеті `liliana-lukash-terraform-state-lesson-8-9`. Не видаляйте бакет, поки в ньому є актуальний state. `terraform destroy` у цьому проєкті також знищує бакет state і DynamoDB-таблицю блокувань, бо вони описані модулем `s3_backend`.

## 1. Terraform

Переконайтеся, що AWS credentials налаштовані для регіону `us-west-2`.

```bash
terraform init
terraform plan
terraform apply
```

Після `apply`:

```bash
terraform output
terraform output -raw rds_endpoint
terraform output -raw rds_port
terraform output -raw ecr_repository_url
terraform output -raw kubeconfig_command
```

Перевірка форматування та синтаксису без звернення до AWS backend:

```bash
terraform fmt -check -recursive
terraform init -backend=false
terraform validate
```

Окрема перевірка модуля бази даних:

```bash
terraform -chdir=modules/rds init -backend=false
terraform -chdir=modules/rds validate
```

Підключення `kubectl`:

```bash
aws eks update-kubeconfig --region us-west-2 --name lesson-8-9-eks
```

Або:

```bash
$(terraform output -raw kubeconfig_command)
kubectl get nodes
kubectl get storageclass
```

## 2. Jenkins

Дочекайтеся адреси LoadBalancer і отримайте URL та пароль адміністратора:

```bash
terraform output -raw jenkins_url_command
terraform output -raw jenkins_admin_password_command

echo "http://$(terraform output -raw jenkins_url_command):8080"
terraform output -raw jenkins_admin_password_command; echo
```

Увійдіть як `admin` (або значення `jenkins_admin_user`).

### Git credentials для GitOps

Pipeline пушить оновлений `values.yaml` у `main` з Jenkins credentials id `github-credentials`:

1. Створіть GitHub Personal Access Token з правом запису в репозиторій.
2. Jenkins → Manage Jenkins → Credentials → Add Credentials.
3. Kind: **Username with password**.
4. Username: ваш GitHub username.
5. Password: PAT.
6. ID: `github-credentials`.

Job `django-app-ci` створюється автоматично через JCasC і читає `Jenkinsfile` з гілки `lesson-8-9`.

## 3. Argo CD

```bash
terraform output -raw argocd_url_command
terraform output -raw argocd_admin_password_command

echo "http://$(terraform output -raw argocd_url_command)"
terraform output -raw argocd_admin_password_command; echo
```

Локальна перевірка Helm charts без кластера:

```bash
helm lint ./charts/django-app
helm template django-app ./charts/django-app
helm lint ./modules/argo_cd/charts
helm template argocd-apps ./modules/argo_cd/charts
```

## 4. Прибирання ресурсів

Спочатку дочекайтеся видалення LoadBalancer-сервісів Jenkins, Argo CD і django-app (або видаліть Helm-релізи), потім знищіть інфраструктуру:

```bash
kubectl delete svc --all -n jenkins --ignore-not-found
kubectl delete svc --all -n argocd --ignore-not-found
kubectl delete svc --all -n django-app --ignore-not-found
terraform destroy
```

**Увага щодо вартості AWS:** RDS / Aurora (`db.t3.medium`), EKS control plane, worker nodes, NAT Gateway, Elastic IP, EBS-томи і LoadBalancer є платними ресурсами. Aurora з `aurora_instance_count >= 2` тарифікує кожен instance окремо. `terraform destroy` видаляє VPC, RDS/Aurora, ECR, EKS, Jenkins, Argo CD, а також **S3-бакет state** та **DynamoDB-таблицю блокувань**. Після перевірки завжди виконуйте `terraform destroy`, щоб не залишати платні ресурси в AWS. Не застосовуйте цю конфігурацію до production-акаунта без зміни пароля БД і `skip_final_snapshot = false`.
