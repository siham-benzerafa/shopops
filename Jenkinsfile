// Jenkinsfile — Build -> Scan Trivy -> Push ECR -> Deploy EKS (microservice "ui")
// Authentification AWS : profil d'instance LabRole de l'EC2 Jenkins. AUCUNE clé AWS ici.
pipeline {
  agent any

  options {
    timestamps()
    disableConcurrentBuilds()
    timeout(time: 40, unit: 'MINUTES')
    buildDiscarder(logRotator(numToKeepStr: '10'))
  }

  // Déclenché par le webhook GitHub (Settings > Webhooks de votre fork)
  triggers { githubPush() }

  environment {
    AWS_REGION               = 'us-east-1'
    AWS_DEFAULT_REGION       = 'us-east-1'
    CLUSTER                  = 'eks-shopops'
    NAMESPACE                = 'retail'
    // Miroirs ECR Public des bases Trivy : évite les limites de débit de GitHub Container Registry
    TRIVY_DB_REPOSITORY      = 'public.ecr.aws/aquasecurity/trivy-db:2'
    TRIVY_JAVA_DB_REPOSITORY = 'public.ecr.aws/aquasecurity/trivy-java-db:1'
    // 1 = le pipeline S'ARRÊTE s'il reste une faille CRITICAL corrigeable ; 0 = rapport seulement
    TRIVY_BLOCK_EXIT_CODE    = '1'
  }

  stages {
    stage('Init') {
      steps {
        script {
          env.AWS_ACCOUNT  = sh(script: 'aws sts get-caller-identity --query Account --output text', returnStdout: true).trim()
          env.ECR_REGISTRY = "${env.AWS_ACCOUNT}.dkr.ecr.${env.AWS_REGION}.amazonaws.com"
          env.IMAGE        = "${env.ECR_REGISTRY}/retail-ui:${env.BUILD_NUMBER}"
        }
        echo "Image cible : ${env.IMAGE}"
      }
    }

    stage('Build Docker Image') {
      steps {
        sh 'docker build -t "$IMAGE" src/ui'
      }
    }

        stage('Trivy Security Scan') {
      steps {
        sh '''
          # /tmp est en RAM (~1 Go) sur Amazon Linux 2023 : trop petit pour la base Java de Trivy.
          # Les fichiers temporaires vont sur le disque (20 Go).
          mkdir -p "$HOME/trivy-tmp"
          export TMPDIR="$HOME/trivy-tmp"

          # 1) Rapport complet (HIGH + CRITICAL), informatif, ne bloque jamais
          trivy image --severity HIGH,CRITICAL --exit-code 0 "$IMAGE"
          # 2) Barrière : bloque seulement les CRITICAL pour lesquelles un correctif existe
          trivy image --severity CRITICAL --ignore-unfixed --exit-code "$TRIVY_BLOCK_EXIT_CODE" "$IMAGE"
        '''
      }
    }

    stage('Push to Amazon ECR') {
      steps {
        sh '''
          aws ecr get-login-password --region "$AWS_REGION" | docker login --username AWS --password-stdin "$ECR_REGISTRY"
          docker push "$IMAGE"
        '''
      }
    }

    stage('Deploy to Amazon EKS') {
      steps {
        script {
          try {
            sh '''
              export KUBECONFIG="$WORKSPACE/.kubeconfig"
              aws eks update-kubeconfig --name "$CLUSTER" --region "$AWS_REGION"
              kubectl -n "$NAMESPACE" set image deployment/ui ui="$IMAGE"
              kubectl -n "$NAMESPACE" rollout status deployment/ui --timeout=300s
            '''
          } catch (err) {
            echo 'Déploiement en échec : retour automatique à la version précédente (rollback)'
            sh '''
              export KUBECONFIG="$WORKSPACE/.kubeconfig"
              kubectl -n "$NAMESPACE" rollout undo deployment/ui || true
            '''
            throw err
          }
        }
      }
    }
  }

  post {
    always {
      sh 'docker image prune -f || true'
      cleanWs()
    }
  }
}
