# Lesson 7. Вивчення Helm

Домашнє завдання курсу **GoIT DevOps CI/CD**, тема 7: вивчення Helm.

Проєкт створює AWS-інфраструктуру в регіоні `us-west-2` і розгортає Django-застосунок з Lesson 4 в Amazon EKS за допомогою Helm:

- віддалене зберігання Terraform state в S3 і блокування через DynamoDB;
- VPC з публічними та приватними підмережами, Internet Gateway, NAT Gateway і тегами Kubernetes для `LoadBalancer`;
- ECR-репозиторій для Docker-образів;
- кластер EKS з managed node group у приватних підмережах;
- Helm chart `django-app` з Deployment, Service `LoadBalancer`, ConfigMap і HorizontalPodAutoscaler.

## Структура каталогу `lesson-7/`

```
lesson-7/
├── main.tf
├── backend.tf
├── outputs.tf
├── README.md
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
│   ├── ecr/
│   │   ├── ecr.tf
│   │   ├── variables.tf
│   │   └── outputs.tf
│   └── eks/
│       ├── eks.tf
│       ├── variables.tf
│       └── outputs.tf
└── charts/
    └── django-app/
        ├── templates/
        │   ├── deployment.yaml
        │   ├── service.yaml
        │   ├── configmap.yaml
        │   └── hpa.yaml
        ├── Chart.yaml
        └── values.yaml
```

Кореневі файли:

- `main.tf` — версія Terraform, AWS provider (`hashicorp/aws` `~> 5.0`, регіон `us-west-2`) і підключення модулів `s3_backend`, `vpc`, `ecr` та `eks`. У модуль EKS передаються `vpc_id`, публічні й приватні підмережі для control plane та приватні підмережі для worker nodes.
- `backend.tf` — конфігурація remote backend: state зберігається в S3 (`liliana-lukash-terraform-state-lesson-7`, ключ `lesson-7/terraform.tfstate`), блокування — у DynamoDB `terraform-locks`.
- `outputs.tf` — вихідні значення: S3-бакет, DynamoDB-таблиця, VPC ID, підмережі, URL ECR-репозиторію, ім’я EKS-кластера, endpoint, CA-сертифікат і готова команда `aws eks update-kubeconfig`.

## Модулі Terraform

### `modules/s3-backend`

Створює інфраструктуру для remote state:

- S3-бакет `liliana-lukash-terraform-state-lesson-7` з увімкненим versioning, шифруванням AES256 і повним блокуванням публічного доступу;
- `force_destroy = true`, щоб `terraform destroy` міг видалити бакет разом із об’єктами під час прибирання після домашки;
- DynamoDB-таблицю `terraform-locks` з ключем `LockID` і режимом `PAY_PER_REQUEST`.

Змінні: `bucket_name`, `table_name`.

### `modules/vpc`

Створює мережу `lesson-7-vpc` (`10.0.0.0/16`):

- 3 публічні підмережі (`10.0.1.0/24`, `10.0.2.0/24`, `10.0.3.0/24`) у зонах `us-west-2a`, `us-west-2b`, `us-west-2c` з `map_public_ip_on_launch = true`;
- 3 приватні підмережі (`10.0.4.0/24`, `10.0.5.0/24`, `10.0.6.0/24`) у тих самих зонах;
- Internet Gateway для публічного трафіку;
- Elastic IP і один NAT Gateway у першій публічній підмережі для вихідного трафіку з приватних підмереж;
- окремі route tables: публічна веде `0.0.0.0/0` на Internet Gateway, приватна — на NAT Gateway;
- теги Kubernetes, щоб Service типу `LoadBalancer` працював одразу після створення кластера:
  - публічні підмережі: `kubernetes.io/role/elb = 1`;
  - приватні підмережі: `kubernetes.io/role/internal-elb = 1`;
  - VPC і всі підмережі: `kubernetes.io/cluster/lesson-7-eks = shared`.

Змінні: `vpc_cidr_block`, `public_subnets`, `private_subnets`, `availability_zones`, `vpc_name`, `cluster_name`.

### `modules/ecr`

Створює ECR-репозиторій `lesson-7-ecr`:

- `image_tag_mutability = "MUTABLE"`;
- сканування образів під час push (`scan_on_push = true`);
- `force_delete = true` для зручного видалення репозиторію разом із образами;
- політику репозиторію, яка дозволяє root-користувачу поточного AWS-акаунта pull і push образів.

Змінні: `ecr_name`, `scan_on_push` (за замовчуванням `true`).

### `modules/eks`

Створює кластер Amazon EKS `lesson-7-eks`:

- IAM-роль control plane з політикою `AmazonEKSClusterPolicy`;
- `aws_eks_cluster` у публічних і приватних підмережах VPC, `endpoint_public_access = true` і `endpoint_private_access = true`;
- IAM-роль worker nodes з політиками `AmazonEKSWorkerNodePolicy`, `AmazonEKS_CNI_Policy` і `AmazonEC2ContainerRegistryReadOnly`;
- managed node group `lesson-7-nodes` у приватних підмережах: `instance_types = ["t3.medium"]`, `scaling_config` з `min_size`, `desired_size` і `max_size`.

Змінні: `cluster_name`, `cluster_version`, `vpc_id`, `subnet_ids`, `private_subnet_ids`, `node_group_name`, `instance_types`, `desired_size`, `min_size`, `max_size`.

Outputs: `cluster_name`, `cluster_endpoint`, `cluster_certificate_authority_data`, `node_group_name`.

## Helm chart `charts/django-app`

Chart розгортає Django-застосунок з Lesson 4:

- `Chart.yaml` — `apiVersion: v2`, `name: django-app`, `type: application`, `version: 0.1.0`, `appVersion: "1.0.0"`;
- `values.yaml` — `replicaCount: 2`, образ ECR, Service `LoadBalancer` (`80` → `8000`), CPU/memory requests і limits, HPA (`minReplicas: 2`, `maxReplicas: 6`, CPU `70%`) і змінні середовища з Lesson 4 (`DJANGO_DEBUG`, `DJANGO_ALLOWED_HOSTS`, `POSTGRES_DB`, `POSTGRES_USER`, `POSTGRES_HOST`, `POSTGRES_PORT` тощо) як демо-значення без реальних секретів;
- `templates/configmap.yaml` — ConfigMap з усіма ключами `.Values.config`;
- `templates/deployment.yaml` — Deployment з образом `.Values.image.repository:.Values.image.tag`, `containerPort: 8000`, `envFrom` на ConfigMap, `resources` і readiness/liveness probes;
- `templates/service.yaml` — Service типу `LoadBalancer`, порт `80` на `targetPort` `8000`;
- `templates/hpa.yaml` — `autoscaling/v2` HorizontalPodAutoscaler, масштабування від 2 до 6 реплік при середньому завантаженні CPU 70%.

Застосунок Lesson 4 під час старту чекає PostgreSQL (`POSTGRES_HOST=db`) і health-сторінка `/` перевіряє з’єднання з базою. Для повної готовності подів PostgreSQL має бути доступний за значеннями з ConfigMap. Для роботи HPA у кластері має бути встановлений Metrics Server.

## Перший запуск і S3 backend (bootstrap)

Бакет і таблиця блокувань створюються **цим самим** Terraform-проєктом, але `backend.tf` уже вказує на S3. Під час першого запуску цих ресурсів ще немає, тому state спочатку зберігають локально, а потім переносять у S3.

1. Тимчасово приберіть або перейменуйте `backend.tf` (або виконайте `terraform init -backend=false` лише для перевірки конфігурації).
2. Створіть бакет і DynamoDB-таблицю разом з іншою інфраструктурою:

```bash
cd lesson-7
terraform init
terraform apply
```

3. Поверніть `backend.tf` на місце і перенесіть state у S3:

```bash
terraform init -migrate-state
```

Після міграції наступні `plan` / `apply` / `destroy` уже працюють із remote state.

## 1. Terraform

Переконайтеся, що AWS credentials налаштовані для регіону `us-west-2`.

Ініціалізація провайдерів і backend:

```bash
cd lesson-7
terraform init
```

Перегляд плану змін без застосування:

```bash
terraform plan
```

Створення інфраструктури (VPC, ECR, EKS, S3 backend):

```bash
terraform apply
```

Після `apply` збережіть outputs:

```bash
terraform output
terraform output -raw ecr_repository_url
terraform output -raw kubeconfig_command
```

Перевірка форматування та синтаксису без звернення до AWS backend:

```bash
terraform fmt -check -recursive
terraform init -backend=false
terraform validate
```

## 2. Налаштування kubectl

Після створення кластера підключіть `kubectl`:

```bash
aws eks update-kubeconfig --region us-west-2 --name lesson-7-eks
```

Або використайте готову команду з Terraform output:

```bash
$(terraform output -raw kubeconfig_command)
```

Перевірте ноди:

```bash
kubectl get nodes
```

Для HPA встановіть Metrics Server, якщо його ще немає в кластері:

```bash
kubectl apply -f https://github.com/kubernetes-sigs/metrics-server/releases/latest/download/components.yaml
kubectl get deployment metrics-server -n kube-system
```

## 3. Збірка і push Docker-образу Lesson 4 в ECR

Образ збирається з гілки `lesson-4` (Dockerfile Django-застосунку). Підставте URL репозиторію з `terraform output -raw ecr_repository_url`.

```bash
# У каталозі з Dockerfile Lesson 4
AWS_REGION=us-west-2
ECR_URL=$(terraform -chdir=lesson-7 output -raw ecr_repository_url)
AWS_ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)

aws ecr get-login-password --region "${AWS_REGION}" \
  | docker login --username AWS --password-stdin "${AWS_ACCOUNT_ID}.dkr.ecr.${AWS_REGION}.amazonaws.com"

docker build -t django-app:latest .
docker tag django-app:latest "${ECR_URL}:latest"
docker push "${ECR_URL}:latest"
```

Якщо ви вже в корені репозиторію на гілці `lesson-7`, спочатку отримайте файли Lesson 4, наприклад:

```bash
git checkout lesson-4 -- Dockerfile entrypoint.sh requirements.txt manage.py config core
```

Після push поверніть робоче дерево або збирайте образ з окремого checkout гілки `lesson-4`.

## 4. Розгортання Helm chart

Встановіть chart, передавши URL образу з ECR:

```bash
cd lesson-7
helm lint ./charts/django-app
helm template django-app ./charts/django-app --set image.repository=<ECR_URL>

helm install django-app ./charts/django-app --set image.repository=<ECR_URL>
```

Приклад:

```bash
helm install django-app ./charts/django-app \
  --set image.repository="$(terraform output -raw ecr_repository_url)"
```

Перевірте поди, Service, ConfigMap і HPA:

```bash
kubectl get pods,svc,hpa,cm
kubectl get svc django-app
kubectl describe hpa django-app
kubectl get configmap django-app-config -o yaml
```

Дочекайтеся зовнішньої адреси LoadBalancer у колонці `EXTERNAL-IP` сервісу `django-app` і відкрийте `http://<EXTERNAL-IP>/`.

Оновлення релізу після зміни values:

```bash
helm upgrade django-app ./charts/django-app --set image.repository=<ECR_URL>
```

## 5. Прибирання ресурсів

Спочатку видаліть Helm-реліз, щоб LoadBalancer і пов’язані AWS-ресурси звільнилися до `terraform destroy`:

```bash
helm uninstall django-app
```

Потім видаліть інфраструктуру:

```bash
cd lesson-7
terraform destroy
```

**Увага щодо вартості AWS:** EKS control plane, worker nodes (`t3.medium`), NAT Gateway, Elastic IP і LoadBalancer є платними ресурсами. `terraform destroy` видаляє не лише VPC, ECR і EKS, а й S3-бакет state та DynamoDB-таблицю блокувань. Після перевірки завжди виконуйте `helm uninstall django-app` і `terraform destroy`, щоб не залишати платні ресурси в AWS.
