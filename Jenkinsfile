pipeline {
  agent {
    kubernetes {
      yaml '''
        apiVersion: v1
        kind: Pod
        spec:
          containers:
            - name: kaniko
              image: gcr.io/kaniko-project/executor:debug
              command:
                - sleep
              args:
                - infinity
              tty: true
            - name: git
              image: alpine/git
              command:
                - sleep
              args:
                - infinity
              tty: true
      '''
    }
  }

  options {
    timestamps()
    disableConcurrentBuilds()
  }

  environment {
    AWS_DEFAULT_REGION = 'us-west-2'
    GIT_REPO_URL       = 'https://github.com/LilianaLukash/my-microservice-project.git'
    GIT_TARGET_BRANCH  = 'main'
    HELM_VALUES_FILE   = 'charts/django-app/values.yaml'
  }

  stages {
    stage('Checkout source code') {
      steps {
        checkout scm
        sh 'ls -la && test -f Dockerfile && test -d charts/django-app'
      }
    }

    stage('Build and push Docker image to Amazon ECR') {
      steps {
        container('kaniko') {
          sh '''
            set -eu
            if [ -z "${ECR_REPOSITORY_URL:-}" ]; then
              echo "ECR_REPOSITORY_URL is not set. Configure the Jenkins global environment variable after terraform apply."
              exit 1
            fi

            /kaniko/executor \
              --context "${WORKSPACE}" \
              --dockerfile "${WORKSPACE}/Dockerfile" \
              --destination "${ECR_REPOSITORY_URL}:${BUILD_NUMBER}" \
              --destination "${ECR_REPOSITORY_URL}:latest" \
              --skip-tls-verify=false
          '''
        }
      }
    }

    stage('Update image.tag in charts/django-app/values.yaml') {
      steps {
        container('git') {
          sh '''
            set -eu
            git config --global --add safe.directory "${WORKSPACE}"
            sed -i "s|^  repository: .*|  repository: ${ECR_REPOSITORY_URL}|" "${HELM_VALUES_FILE}"
            sed -i "s|^  tag: .*|  tag: \\"${BUILD_NUMBER}\\"|" "${HELM_VALUES_FILE}"
            echo "Updated Helm values:"
            grep -A3 "^image:" "${HELM_VALUES_FILE}"
          '''
        }
      }
    }

    stage('Commit and push values.yaml to main') {
      steps {
        container('git') {
          withCredentials([usernamePassword(
            credentialsId: 'github-credentials',
            usernameVariable: 'GIT_USER',
            passwordVariable: 'GIT_TOKEN'
          )]) {
            sh '''
              set -eu
              git config user.email "jenkins@liliana-lukash.local"
              git config user.name "Jenkins CI"
              git checkout -B "${GIT_TARGET_BRANCH}"
              git add "${HELM_VALUES_FILE}"
              if git diff --cached --quiet; then
                echo "No Helm values changes to commit"
                exit 0
              fi
              git commit -m "Update django-app image tag to ${BUILD_NUMBER}"
              git push "https://${GIT_USER}:${GIT_TOKEN}@github.com/LilianaLukash/my-microservice-project.git" "HEAD:${GIT_TARGET_BRANCH}"
            '''
          }
        }
      }
    }
  }

  post {
    success {
      echo "Image ${ECR_REPOSITORY_URL}:${BUILD_NUMBER} pushed. Argo CD will sync charts/django-app from main."
    }
    failure {
      echo 'Pipeline failed. Check Kaniko, ECR permissions, and github-credentials.'
    }
  }
}
